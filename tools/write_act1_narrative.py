#!/usr/bin/env python3
"""
Gate 2 Overhauled Act I Narrative Script for Bellwater.
- Strict progression gating on every War Table & Skiff choice (zero sequence-breaks!)
- Exact synced shop prices matching data/items.json + multi-buy return loop
- Tessa daily-salve flag (resets on battle victory; zero infinite salve exploit)
- Elena recruits ONLY Elena (Maren has her own Keep recruitment scene in Oakhaven Inn)
- Wires BOTH salt_pans_skirmish and citadel_gate_clash encounters
- Real 3-stage political negotiation with Margrave Aldric at the Final Council
- Distinct, grounded human voices with zero [i] tags, zero borrowed nouns, every box <= 30 words
"""

import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DLG_DIR = os.path.join(ROOT, "data", "dialogue")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from narrative_banter_extra import build_pair_vignettes


def say(speaker, portrait, side, text):
    words = text.split()
    assert len(words) <= 30, f"Box too long ({len(words)} words) for {speaker}: {text}"
    assert "[i]" not in text.lower() and "[/i]" not in text.lower(), f"Stage direction in {text}"
    return {"type": "say", "speaker": speaker, "portrait": portrait, "side": side, "text": text}


def sfx(name):
    return {"type": "play_sfx", "sfx": name}


def emote(actor, icon):
    return {"type": "emote", "actor": actor, "icon": icon}


def face(actor, direction):
    return {"type": "face", "actor": actor, "dir": direction}


def shake(intensity=5.0, duration=0.25):
    return {"type": "shake", "intensity": intensity, "duration": duration}


def flag(name, value=True):
    return {"type": "set_flag", "flag": name, "value": value}


def obj(text):
    return {"type": "set_objective", "text": text}


def recruit(hero_id, add_to_party=False):
    return {"type": "recruit", "hero_id": hero_id, "add_to_party": add_to_party}


def choice(prompt, options):
    return {"type": "choice", "prompt": prompt, "options": options}


def build_act1_road_and_keep():
    scenes = {
        "intro_sluice_road": {
            "id": "intro_sluice_road",
            "steps": [
                say("Bram", "bram_neutral", "right",
                    "Keep your boots on the dry cobbles, Tomas. Veren's riders have been shaking down every olive cart since sunrise."),
                say("Tomas", "tomas_determined", "left",
                    "Nadia's already riding for Highbridge to talk Henrik down. If we don't secure Bellwater Keep before nightfall, she has no leverage."),
                say("Sera", "sera_warm", "right",
                    "Wait. Smell fresh cedar sawdust? Somebody's timber cart threw a wheel just past the first stone bend."),
                say("Bram", "bram_warm", "right",
                    "Could be Pietro from the South Yard. If Veren tried to seize his seasoned keel planks, he won't be in a polite mood."),
                say("Tomas", "tomas_warm", "left",
                    "Good. Let's check the road, recruit anyone Veren pushed off the quay, and cross south to Bellwater Keep."),
                flag("sluice_road_intro_seen", True),
                obj("Cross south to Bellwater Keep and break Veren's roadblock on Sluice-Gate Road.")
            ]
        },
        "event_sluice_road_patrol": {
            "id": "event_sluice_road_patrol",
            "steps": [
                emote("veren_patrol", "!"),
                say("Veren Toll-Guard", "veren_officer_neutral", "right",
                    "Road to Highbridge is sealed under the Margrave's tariff writ. Lay down that boat-hook and walk back to Oakhaven."),
                say("Tomas", "tomas_determined", "left",
                    "Three coves move flour across this causeway. A piece of wax from Veren doesn't feed anybody."),
                say("Bram", "bram_stern", "right",
                    "Watch the crossbows behind the low wall, lad. Press their front line fast before they reload."),
                say("Veren Toll-Guard", "veren_officer_neutral", "right",
                    "Captain Henrik warned us Oakhaven's lock-hands were stubborn. Hold the cobbles — nobody passes."),
                {"type": "start_battle", "encounter_id": "sluice_road_patrol"}
            ]
        },
        "after_sluice_road_patrol": {
            "id": "after_sluice_road_patrol",
            "steps": [
                say("Bram", "bram_warm", "right",
                    "Roadblock's cleared. Notice how fast those levies threw down their pikes once the sergeant went down?"),
                say("Sera", "sera_neutral", "right",
                    "They dropped a dispatch seal in the dust. Read this — Veren doubled the grain duty at Highbridge too."),
                say("Tomas", "tomas_determined", "left",
                    "We still can't march east until Bellwater's causeway is safe and the flooded Salt Pans stop choking the canal. Let's check the Keep."),
                obj("Defend Bellwater Keep from Clara's Strategy Table and drain the Salt Pans of Mire.")
            ]
        },
        "intro_bellwater_keep": {
            "id": "intro_bellwater_keep",
            "steps": [
                sfx("bell_toll"),
                say("Elena", "elena_neutral", "right",
                    "Two strokes on the rising tide. Four winters since anyone crossed that stone bridge with work on their mind."),
                say("Tomas", "tomas_warm", "left",
                    "Still smells like salt limestone and cedar beams. My uncle brought me out here whenever the autumn gales topped the Oakhaven wall."),
                say("Bram", "bram_warm", "right",
                    "High water cuts this rock off twice a day. Give us twenty stubborn hands and Veren couldn't take those steps in a month."),
                say("Clara", "clara_neutral", "right",
                    "Walls only buy you a week, helmsman. After that you need fresh water, iron bolts, flour, and clean soundings."),
                say("Tomas", "tomas_determined", "left",
                    "Then help us build it properly, Clara. Speak with us in the courtyard — and Maren back at Oakhaven Inn might bring her kettle up here too."),
                flag("bellwater_keep_arrived", True),
                obj("Recruit Elena and Clara in Bellwater Courtyard, then open the Strategy Table inside the Hall.")
            ]
        },
        "hall_clara_war_table": {
            "id": "hall_clara_war_table",
            "steps": [
                say("Clara", "clara_determined", "right",
                    "Every tide-mark and Veren picket from Oakhaven to the Citadel sits pinned on this oak table. What's our next move, Tomas?"),
                choice("Bellwater Strategy Table:", [
                    {"label": "Defend Bellwater Causeway (War-Room Battle 1)", "next_scene": "launch_war_causeway",
                     "require_flag": "bellwater_keep_arrived", "hide_if_flag": "war_causeway_won"},
                    {"label": "Break the Sluice Harbor Blockade (War-Room Battle 2)", "next_scene": "launch_war_harbor",
                     "require_flag": "duel_henrik_won", "hide_if_flag": "war_sluice_harbor_won"},
                    {"label": "Review Keep Coalition Status", "next_scene": "clara_keep_status"},
                    {"label": "Discuss Margrave Aldric's inland supply crisis", "next_scene": "clara_aldric_brief"},
                    {"label": "Read the sixty-year harbor charter with Elena", "next_scene": "pair_clara_elena", "require_recruited": "elena"},
                    {"label": "Compare coastal tide-charts with Captain Henrik", "next_scene": "pair_clara_henrik", "require_recruited": "henrik"},
                    {"label": "Hold Tier 2 Keep Council", "next_scene": "keep_council_tier2", "min_tier": 2, "hide_if_flag": "tier2_council_seen"},
                    {"label": "Hold Tier 3 Free Coast Council", "next_scene": "keep_council_tier3", "min_tier": 3},
                    {"label": "Step back from the table", "action": "close"}
                ])
            ]
        },
        "clara_aldric_brief": {
            "id": "clara_aldric_brief",
            "steps": [
                say("Clara", "clara_neutral", "right",
                    "Aldric isn't cruel for sport, Tomas. That's what makes him harder to beat. Two dry summers left Veren's upland valleys short of preserved fish and salt."),
                say("Tomas", "tomas_neutral", "left",
                    "So instead of paying coastal market prices, he seized the upriver floodgates to squeeze the three harbors into signing his charter."),
                say("Clara", "clara_determined", "right",
                    "Exactly. If we only fight him with boat-hooks, his lords call us smugglers. If all three towns stand behind one charter, he has to bargain."),
                say("Bram", "bram_warm", "right",
                    "Salt pays for wheat; wheat pays for salt. Neither valley eats if the locks stay rusted shut."),
                say("Clara", "clara_neutral", "right",
                    "Keep that in mind when you face Nadia again. She isn't wrong about winter hunger — only about surrendering the keys.")
            ]
        },
        "launch_war_causeway": {
            "id": "launch_war_causeway",
            "steps": [
                say("Clara", "clara_determined", "right",
                    "Henrik's vanguard just crossed Olive Ridge toward our causeway. If any Veren regiment reaches Abbey Gate, they seal us on this rock."),
                say("Tomas", "tomas_determined", "left",
                    "Then Abbey Gate holds at all costs. Bram, keep your harbor skiffs in the south shallows — they fight far stronger on water."),
                say("Clara", "clara_determined", "right",
                    "My crossbows can fire volleys from behind the gate wall without taking counter-blows. Sound the bell!"),
                {"type": "start_warroom", "war_id": "war_causeway_defense"}
            ]
        },
        "after_war_causeway": {
            "id": "after_war_causeway",
            "steps": [
                sfx("bell_toll"),
                say("Clara", "clara_determined", "right",
                    "The causeway held. Three fishing skiffs from East Cove already tied up at our pier with salt cod and oars."),
                say("Bram", "bram_warm", "right",
                    "Word moves faster than tidewater along this coast. Half of Oakhaven heard an apprentice lock-keeper held off Henrik's vanguard."),
                say("Sera", "sera_determined", "right",
                    "Don't unpack yet. A salt-raker from Mire just rowed in — Veren shut the lower weir and flooded the Salt Pans."),
                say("Tomas", "tomas_determined", "left",
                    "If the curing beds drown, nobody preserves fish for winter. Clear the roadblock and drain the Salt Pans before we head to Highbridge."),
                obj("Clear Veren's roadblock on Sluice-Gate Road and drain the Salt Pans of Mire.")
            ]
        },
        "launch_war_harbor": {
            "id": "launch_war_harbor",
            "steps": [
                say("Clara", "clara_determined", "right",
                    "Veren stretched a heavy iron boom-chain across the harbor mouth beneath Sluice Citadel. Break that chain and their landing opens."),
                say("Tomas", "tomas_determined", "left",
                    "Send our skiffs straight down the outer channel while our vanguard pins their pikemen on West Lock Bastion. Don't burn merchant hulls."),
                say("Clara", "clara_determined", "right",
                    "Seize the Iron Boom-Chain or rout their fleet — and keep Bellwater Pier secure behind us. Raise the harbor lantern!"),
                {"type": "start_warroom", "war_id": "war_sluice_harbor"}
            ]
        },
        "after_war_sluice_harbor": {
            "id": "after_war_sluice_harbor",
            "steps": [
                sfx("bell_toll"),
                flag("citadel_intro_seen", True),
                say("Bram", "bram_warm", "right",
                    "Hear that iron chain snap? Half the gulls in the bay jumped ten feet off the pilings."),
                say("Tomas", "tomas_determined", "left",
                    "Look up at the Twin Floodgates. Every grain barge and salt skiff on this coast passes beneath those two stone arches."),
                say("Sera", "sera_determined", "right",
                    "Look how high Veren banked the river behind the upper doors. One hard frost with those sluices shut and our canals freeze dry."),
                say("Bram", "bram_stern", "right",
                    "Wait — look on the southern bastion steps. That's Captain Henrik standing bareheaded with his Veren cloak folded over his arm."),
                say("Clara", "clara_determined", "right",
                    "Fishing boats from all three harbors are holding the outer channel behind us. Now Aldric has to look down and see the whole coast."),
                say("Tomas", "tomas_determined", "left",
                    "Henrik's partisan is grounded. Let's hear what happened inside the gatehouse before we face the bridge guard and bring Nadia home."),
                obj("Speak with Captain Henrik on the bastion, break the Citadel vanguard, and confront Nadia.")
            ]
        },
        "clara_keep_status": {
            "id": "clara_keep_status",
            "steps": [
                say("Clara", "clara_neutral", "right",
                    "Gather at least fourteen companions along the coast before you face Margrave Aldric at the Citadel gatehouse."),
                say("Clara", "clara_determined", "right",
                    "Check Oakhaven Inn for Maren, Sluice-Gate Road, the Salt Pans of Mire, Highbridge Market, and the Citadel bastion. Every craft strengthens our Compact."),
                say("Tomas", "tomas_warm", "left",
                    "And every workshop running inside this courtyard proves the three harbors can feed themselves without Veren's padlock.")
            ]
        },
        "keep_dario_smithy": {
            "id": "keep_dario_smithy",
            "steps": [
                say("Dario", "dario_neutral", "right",
                    "Coal's white-hot and the quenching trough is full. Need your crew's iron tempered, Tomas?"),
                choice("Dario's Courtyard Smithy:", [
                    {"label": "Temper Roster Weapons (+4 ATK)", "action": "upgrade_weapons"},
                    {"label": "Ask why he walked away from Veren's silver", "next_scene": "banter_dario_chains"},
                    {"label": "Ask how he gets along with Pietro and Goran", "next_scene": "banter_dario_craft"},
                    {"label": "Listen to Dario and Goran debate iron vs stone", "next_scene": "pair_dario_goran", "require_recruited": "goran"},
                    {"label": "Keep the bellows moving, Dario", "action": "close"}
                ])
            ]
        },
        "hall_maren_hearth": {
            "id": "hall_maren_hearth",
            "steps": [
                say("Maren", "maren_neutral", "right",
                    "Hauled my big copper kettle up from Oakhaven before Veren could tax the broth. Sit by the abbey fire, Tomas."),
                choice("Bellwater Keep Hearth:", [
                    {"label": "Rest by the abbey fire (Restore Full HP & SP)", "action": "rest_inn"},
                    {"label": "Ask how Oakhaven is holding up", "next_scene": "banter_maren_oakhaven"},
                    {"label": "Ask about Nadia's childhood visits", "next_scene": "banter_maren_nadia"},
                    {"label": "Watch Maren and Rosa swap hearth secrets", "next_scene": "pair_maren_rosa", "require_recruited": "rosa"},
                    {"label": "Join Maren serving supper to Captain Henrik", "next_scene": "pair_maren_henrik", "require_recruited": "henrik"},
                    {"label": "Just checking the kettle, Maren", "action": "close"}
                ])
            ]
        },
        "hall_bram_chat": {
            "id": "hall_bram_chat",
            "steps": [
                say("Bram", "bram_warm", "right",
                    "Smoke curling from Bellwater's chimneys again, and warm bread downstairs. Almost makes my bad knee stop groaning."),
                choice("Talk with Bram:", [
                    {"label": "Ask about his old tugboat days", "next_scene": "banter_bram_tugboat"},
                    {"label": "Ask what he thinks of Nadia's choice", "next_scene": "banter_bram_nadia"},
                    {"label": "Listen to Bram and Pietro argue cedar vs oak", "next_scene": "pair_bram_pietro", "require_recruited": "pietro"},
                    {"label": "Share a warm mug with Bram and Henrik", "next_scene": "pair_bram_henrik", "require_recruited": "henrik"},
                    {"label": "Talk about marching on the Citadel", "next_scene": "citadel_eve_camp", "require_flag": "duel_henrik_won"},
                    {"label": "Remember Tomas's uncle at Oakhaven Lock", "next_scene": "oakhaven_dock_council"},
                    {"label": "See you on the pier, Bram", "action": "close"}
                ])
            ]
        },
        "hall_lukas_locks": {
            "id": "hall_lukas_locks",
            "steps": [
                say("Lukas", "lukas_neutral", "right",
                    "Greased the abbey cistern gears with olive pressings. Clean rainwater for two hundred people if Veren tries a siege."),
                choice("Talk with Lukas:", [
                    {"label": "Ask how the sixty-year canal charter worked", "next_scene": "banter_lukas_charter"},
                    {"label": "Ask about the Sluice Citadel's twin gates", "next_scene": "banter_lukas_citadel"},
                    {"label": "Inspect the abbey cistern culvert with Goran", "next_scene": "pair_lukas_goran", "require_recruited": "goran"},
                    {"label": "Good work, Lukas", "action": "close"}
                ])
            ]
        },
        "hall_elena_clinic": {
            "id": "hall_elena_clinic",
            "steps": [
                say("Elena", "elena_neutral", "right",
                    "The abbey cloister feels warm again. Fewer scrapes on the watch today, thank the tide."),
                choice("Talk with Elena:", [
                    {"label": "Ask about the bronze Bellwater tide-bell", "next_scene": "banter_elena_bell"},
                    {"label": "Ask why she stayed alone four winters", "next_scene": "banter_elena_winters"},
                    {"label": "Walk the south herb terrace with Tessa", "next_scene": "pair_tessa_elena", "require_recruited": "tessa"},
                    {"label": "Leave her in peace", "action": "close"}
                ])
            ]
        },
        "hall_noemi_ledger": {
            "id": "hall_noemi_ledger",
            "steps": [
                say("Noemi", "noemi_neutral", "right",
                    "Every toll receipt my skiff smuggled out of Highbridge sits right here on this bench. Clara's using them to map Veren's pockets."),
                choice("Talk with Noemi:", [
                    {"label": "Ask what the Veren toll slips revealed", "next_scene": "banter_noemi_books"},
                    {"label": "Ask about running grain through fog", "next_scene": "banter_noemi_fog"},
                    {"label": "Compare Mire soundings with Ines", "next_scene": "pair_ines_noemi", "require_recruited": "ines"},
                    {"label": "See you on the pier, Noemi", "action": "close"}
                ])
            ]
        },
        "keep_pietro_pier": {
            "id": "keep_pietro_pier",
            "steps": [
                say("Pietro", "pietro_neutral", "right",
                    "Watch how that cedar hull rides the chop, Tomas. Caulked every seam myself — fastest keel between here and the Citadel."),
                choice("Talk with Pietro:", [
                    {"label": "Ask how coastal boats beat Veren galleys", "next_scene": "banter_pietro_boats"},
                    {"label": "Ask about his old wager with Bram", "next_scene": "banter_pietro_bram"},
                    {"label": "Inspect Dario's bronze rudder-pintles", "next_scene": "pair_pietro_dario", "require_recruited": "dario"},
                    {"label": "Tune the sloop's lateen sail with Noemi", "next_scene": "pair_noemi_pietro", "require_recruited": "noemi"},
                    {"label": "Keep caulking, Pietro", "action": "close"}
                ])
            ]
        },
        "keep_rosa_hearth": {
            "id": "keep_rosa_hearth",
            "steps": [
                say("Rosa", "rosa_neutral", "right",
                    "Twelve rosemary loaves pulled from the stone oven before noon. Nobody holds a pier straight on an empty belly."),
                choice("Talk with Rosa:", [
                    {"label": "Ask about the olive terraces above Highbridge", "next_scene": "banter_rosa_olives"},
                    {"label": "Ask how she and Maren split the kitchen", "next_scene": "banter_rosa_maren"},
                    {"label": "Hear Rosa challenge Farid's olive-oil prices", "next_scene": "pair_rosa_farid", "require_recruited": "farid"},
                    {"label": "Smells good, Rosa", "action": "close"}
                ])
            ]
        },
        "keep_farid_stall": {
            "id": "keep_farid_stall",
            "steps": [
                say("Farid", "farid_neutral", "right",
                    "Honest weights, zero Veren tariff stamps, and dry bandages. Stock your satchel before crossing the bridge, Tomas."),
                choice("Farid's Coastal Chandlery:", [
                    {"label": "Buy Rosemary Salve (25 Crowns — +55 HP)", "action": "buy_item", "item_id": "rosemary_salve", "qty": 1, "return_scene": "keep_farid_stall"},
                    {"label": "Buy Hearth Loaf (60 Crowns — +40 HP all)", "action": "buy_item", "item_id": "hearth_loaf", "qty": 1, "return_scene": "keep_farid_stall"},
                    {"label": "Buy Brine Tonic (45 Crowns — +24 SP)", "action": "buy_item", "item_id": "brine_tonic", "qty": 1, "return_scene": "keep_farid_stall"},
                    {"label": "Buy Harbor Salts (80 Crowns — Revive)", "action": "buy_item", "item_id": "smelling_salts", "qty": 1, "return_scene": "keep_farid_stall"},
                    {"label": "Ask Farid about coastal trade routes", "next_scene": "banter_farid_trade"},
                    {"label": "Watch Farid haggle gear oil with Lukas", "next_scene": "pair_farid_lukas", "require_recruited": "lukas"},
                    {"label": "Close ledger", "action": "close"}
                ])
            ]
        },
        "keep_tessa_herbs": {
            "id": "keep_tessa_herbs",
            "steps": [
                {"type": "jump_if_flag", "flag": "tessa_daily_salve_given", "scene": "keep_tessa_herbs_chat"},
                say("Tessa", "tessa_neutral", "right",
                    "The wild sage took right to Bellwater's terrace wall. Take one fresh salve for the road — bring me back stories after your next skirmish."),
                {"type": "give_item", "item_id": "rosemary_salve", "qty": 1},
                flag("tessa_daily_salve_given", True),
                {"type": "jump_scene", "scene": "keep_tessa_herbs_chat"}
            ]
        },
        "keep_tessa_herbs_chat": {
            "id": "keep_tessa_herbs_chat",
            "steps": [
                say("Tessa", "tessa_neutral", "right",
                    "Next batch of rosemary poultice is still steeping. Need anything else before you head out, Tomas?"),
                choice("Talk with Tessa:", [
                    {"label": "Ask about tending bruised dockhands in Highbridge", "next_scene": "banter_tessa_mail"},
                    {"label": "Ask how Sera's sling practice is going", "next_scene": "banter_tessa_sera"},
                    {"label": "Watch Tessa and Sera mix sage poultice", "next_scene": "pair_sera_tessa", "require_recruited": "sera"},
                    {"label": "Stay safe, Tessa", "action": "close"}
                ])
            ]
        },
        "keep_noemi_skiff": {
            "id": "keep_noemi_skiff",
            "steps": [
                say("Noemi", "noemi_neutral", "right",
                    "Oars are shipped and the chop's light, Tomas. Where along the open coast do you need a fast skiff?"),
                choice("Noemi's Coastal Skiff:", [
                    {"label": "Sail to Oakhaven Pier", "action": "travel", "target_map": "oakhaven_pier", "target_spawn": "default"},
                    {"label": "Sail to Salt Pans of Mire", "action": "travel", "target_map": "salt_pans", "target_spawn": "from_road",
                     "require_flag": "war_causeway_won"},
                    {"label": "Sail to Highbridge Market", "action": "travel", "target_map": "highbridge_market", "target_spawn": "from_road",
                     "require_all_flags": ["sluice_road_cleared", "war_causeway_won", "salt_pans_boss_won"]},
                    {"label": "Sail to The Sluice Citadel", "action": "travel", "target_map": "sluice_citadel", "target_spawn": "from_highbridge",
                     "require_all_flags": ["duel_henrik_won", "war_sluice_harbor_won"]},
                    {"label": "Stay at Bellwater Keep", "action": "close"}
                ])
            ]
        },
        "keep_goran_wall": {
            "id": "keep_goran_wall",
            "steps": [
                say("Goran", "goran_neutral", "right",
                    "Re-mortared twelve loose blocks along the east parapet this morning. Veren's rams could chew on that limestone till spring."),
                choice("Talk with Goran:", [
                    {"label": "Ask about the old limestone quarries", "next_scene": "banter_goran_stone"},
                    {"label": "Ask how the sea-wall held at high tide", "next_scene": "banter_goran_tide"},
                    {"label": "Inspect the tide-bell belfry with Elena", "next_scene": "pair_goran_elena", "require_recruited": "elena"},
                    {"label": "Solid work, Goran", "action": "close"}
                ])
            ]
        },
        "keep_ines_yard": {
            "id": "keep_ines_yard",
            "steps": [
                say("Ines", "ines_neutral", "right",
                    "Wind's backing southeast off the flats. Keep our bowmen on the high curb and no scout boat slips past unnoticed."),
                choice("Talk with Ines:", [
                    {"label": "Ask about charting the Mire shoals", "next_scene": "banter_ines_marsh"},
                    {"label": "Ask how she reads Veren signal flags", "next_scene": "banter_ines_signals"},
                    {"label": "Compare inland ridge notes with Matteo", "next_scene": "pair_ines_matteo", "require_recruited": "matteo"},
                    {"label": "Keep sharp eyes, Ines", "action": "close"}
                ])
            ]
        },
        "keep_matteo_watch": {
            "id": "keep_matteo_watch",
            "steps": [
                say("Matteo", "matteo_neutral", "right",
                    "Fitted clean amber panes in the bell-tower lantern. Now Oakhaven's fishing boats can read our tide signals in heavy spray."),
                choice("Talk with Matteo:", [
                    {"label": "Ask what made him tear off Veren's badge", "next_scene": "banter_matteo_badge"},
                    {"label": "Ask about Captain Henrik's reputation", "next_scene": "banter_matteo_henrik"},
                    {"label": "Stay warm up there, Matteo", "action": "close"}
                ])
            ]
        }
    }
    return {"scenes": scenes}


def build_act1_salt_and_highbridge():
    scenes = {
        "intro_salt_pans": {
            "id": "intro_salt_pans",
            "steps": [
                say("Sera", "sera_neutral", "right",
                    "Look at that standing brine. Veren dropped the lower weir and backed the whole canal straight across Mire's curing pans."),
                say("Bram", "bram_stern", "right",
                    "Three days under brackish floodwater ruins the autumn salt crust. Without Mire salt, Oakhaven can't barrel fish for winter."),
                say("Tomas", "tomas_determined", "left",
                    "See the three brass sluice wheels on the stone dikes — West, North, and East? Crack all three and the central culvert drains."),
                say("Sera", "sera_determined", "right",
                    "Watch the reeds too. Floodwater drove salt-crabs onto the causeway, and there are stranded folk out on the dry stones."),
                flag("salt_pans_intro_seen", True),
                obj("Open all three sluice wheels (West, North, East) in the Salt Pans of Mire and clear the central culvert.")
            ]
        },
        "event_salt_pans_skirmish": {
            "id": "event_salt_pans_skirmish",
            "steps": [
                say("Sera", "sera_determined", "right",
                    "Giant salt-crabs and marsh herons — the high water drove them right onto the eastern stone dike!"),
                say("Tomas", "tomas_determined", "left",
                    "Drive them back into the outer pools without hurting the dike masonry. Watch their pincers!"),
                {"type": "start_battle", "encounter_id": "salt_pans_skirmish"}
            ]
        },
        "salt_valve_a": {
            "id": "salt_valve_a",
            "steps": [
                {"type": "jump_if_flag", "flag": "valve_a_open", "scene": "salt_valve_already_open"},
                sfx("valve_turn"),
                shake(4.0, 0.25),
                flag("valve_a_open", True),
                say("Tomas", "tomas_determined", "left",
                    "West sluice wheel broke free. Hear that rush? The outer brine trench is already dropping two inches."),
                say("Bram", "bram_neutral", "right",
                    "That relieves the western dike. Crack the North and East wheels before the tide turns back in.")
            ]
        },
        "salt_valve_b": {
            "id": "salt_valve_b",
            "steps": [
                {"type": "jump_if_flag", "flag": "valve_b_open", "scene": "salt_valve_already_open"},
                sfx("valve_turn"),
                shake(4.5, 0.25),
                flag("valve_b_open", True),
                say("Tomas", "tomas_determined", "left",
                    "North wheel is spinning clean. Wait — did you feel the stone bridge shudder under our boots?"),
                say("Sera", "sera_determined", "right",
                    "Something huge rolled beneath the central culvert. Whatever Veren dropped down there is fighting the chains.")
            ]
        },
        "salt_valve_c": {
            "id": "salt_valve_c",
            "steps": [
                {"type": "jump_if_flag", "flag": "valve_c_open", "scene": "salt_valve_already_open"},
                sfx("valve_turn"),
                shake(5.0, 0.30),
                flag("valve_c_open", True),
                say("Tomas", "tomas_determined", "left",
                    "East sluice wheel is latched wide open. Once all three wheels are turned, head back to the central platform.")
            ]
        },
        "salt_valve_already_open": {
            "id": "salt_valve_already_open",
            "steps": [
                say("Tomas", "tomas_neutral", "left",
                    "This brass sluice wheel is already latched open. Brine is pouring clean through the spillway.")
            ]
        },
        "event_salt_pans_boss": {
            "id": "event_salt_pans_boss",
            "steps": [
                {"type": "jump_if_all_flags", "flags": ["valve_a_open", "valve_b_open", "valve_c_open"], "scene": "event_salt_pans_boss_ready"},
                say("Tomas", "tomas_neutral", "left",
                    "The central culvert is still choked waist-deep. We have to crack all three outer sluice wheels — West, North, and East — before it drains."),
                say("Bram", "bram_neutral", "right",
                    "Check each stone dike for any wheel that isn't marked OPEN yet, then come back to the center.")
            ]
        },
        "event_salt_pans_boss_ready": {
            "id": "event_salt_pans_boss_ready",
            "steps": [
                shake(8.0, 0.35),
                sfx("hit_heavy"),
                say("Bram", "bram_stern", "right",
                    "Gods above — that's the old Brine-Shell Matriarch. Veren's sunken anchor-chains got wrapped right across her carapace!"),
                say("Sera", "sera_determined", "right",
                    "No wonder she's battering the stone piers — the iron links are cutting into her shell!"),
                say("Tomas", "tomas_determined", "left",
                    "Aim for Veren's iron shackles, everyone. Snap the chains off her back and let her slip safely into deep water!"),
                {"type": "start_battle", "encounter_id": "salt_pans_boss"}
            ]
        },
        "after_salt_pans_boss": {
            "id": "after_salt_pans_boss",
            "steps": [
                sfx("bell_toll"),
                say("Tomas", "tomas_warm", "left",
                    "The last iron link parted clean. Look at her glide back through the sea-arch — she didn't even scratch the dike."),
                say("Bram", "bram_warm", "right",
                    "And listen to the pans draining. By tomorrow noon Mire's rakers can save the whole autumn salt harvest."),
                {"type": "jump_if_all_flags", "flags": ["sluice_road_cleared", "war_causeway_won"], "scene": "after_salt_pans_highbridge_ready"},
                say("Sera", "sera_determined", "right",
                    "Before we can march east into Highbridge, we still need to clear Veren's roadblock on Sluice-Gate Road."),
                obj("Clear Veren's roadblock on Sluice-Gate Road to open the approach to Highbridge Market.")
            ]
        },
        "after_salt_pans_highbridge_ready": {
            "id": "after_salt_pans_highbridge_ready",
            "steps": [
                say("Sera", "sera_warm", "right",
                    "Two favors the Brine Coast won't forget. Ready to take the Highbridge road east and find Nadia, Tomas?"),
                say("Tomas", "tomas_determined", "left",
                    "Ready. She rode up there hoping Veren's ink was gentler than their halberds. Let's reach her before she signs."),
                obj("Take Sluice-Gate Road east into Highbridge Market.")
            ]
        },
        "intro_highbridge": {
            "id": "intro_highbridge",
            "steps": [
                say("Tomas", "tomas_neutral", "left",
                    "Veren pennants hung on every bridge pillar. Half the flour booths are boarded shut at noon."),
                say("Bram", "bram_stern", "right",
                    "Look at the fishmongers along the stone steps. Nobody's calling prices. A quiet harbor market is a scared town."),
                say("Sera", "sera_determined", "right",
                    "There — up on the center bridge span. Nadia's talking with Captain Henrik with a waxed charter under her arm."),
                say("Tomas", "tomas_determined", "left",
                    "Talk to the folk along the quay first so we know what Aldric's bailiffs demanded, then walk up to the bridge."),
                flag("highbridge_intro_seen", True),
                obj("Speak with Highbridge townsfolk and confront Nadia and Captain Henrik on the bridge span.")
            ]
        },
        "event_highbridge_duel": {
            "id": "event_highbridge_duel",
            "steps": [
                face("nadia_bridge", "left"),
                say("Nadia", "nadia_troubled", "left",
                    "Tomas — keep your boat-hook down. Give me thirty seconds before Bram starts yelling."),
                say("Nadia", "nadia_troubled", "left",
                    "Margrave Aldric signed a winter grain pledge this morning. Five hundred sacks for Oakhaven and Highbridge the hour both councils ratify."),
                say("Tomas", "tomas_determined", "left",
                    "Five hundred sacks of inland wheat, paid for with every canal lock on the coast? Look at the boarded stalls behind you, Nadia."),
                say("Nadia", "nadia_determined", "left",
                    "I do look at them. I also read the harbor granary tally in my father's desk. Oakhaven has eleven days of flour left."),
                say("Nadia", "nadia_troubled", "left",
                    "If Veren sends siege barges next week, boarded stalls become burned roofs. I won't gamble our neighbors' winter on pride."),
                say("Tomas", "tomas_determined", "left",
                    "Three coves already rallied at Bellwater Keep. We held the causeway against Henrik and saved Mire's salt pans — we aren't begging."),
                say("Nadia", "nadia_troubled", "left",
                    "Then you've already gotten Aldric's attention. I'm riding with Captain Henrik to the Sluice Citadel to press for fair terms before armies march."),
                sfx("steel_draw"),
                emote("henrik_bridge", "!"),
                say("Captain Henrik", "henrik_stern", "right",
                    "She asked for safe conduct, lock-keeper, and she has my word. You don't cross this span past my guard."),
                say("Tomas", "tomas_determined", "left",
                    "Then step in front of your halberdiers, Captain. Just you and me on the center flagstones — no crossbows."),
                say("Captain Henrik", "henrik_neutral", "right",
                    "Fair. Stand clear, men. Let's see if Oakhaven's apprentice fights as straight as he speaks."),
                {"type": "story_lock_hero", "hero_id": "nadia"},
                {"type": "start_duel", "duel_id": "duel_henrik_bridge"}
            ]
        },
        "after_duel_henrik": {
            "id": "after_duel_henrik",
            "steps": [
                say("Captain Henrik", "henrik_neutral", "right",
                    "Steady stance, clean parry, and you pulled the last sweep off my collarbone. You've got real discipline, Tomas."),
                say("Nadia", "nadia_troubled", "left",
                    "I'm not your enemy, Tomas. If Bellwater Keep can truly unite the coast without starving Oakhaven, show me at the Citadel."),
                say("Tomas", "tomas_warm", "left",
                    "Watch the fine print inside that fortress, Nadia. When you see what Aldric really wrote, we'll be outside the floodgate."),
                say("Bram", "bram_stern", "right",
                    "Let her ride, lad. Back to Clara's War Table at Bellwater Hall — we have to break Veren's harbor boom-chain before we can reach the Citadel."),
                flag("henrik_respect_earned", True),
                obj("Return to Bellwater Hall, launch the Sluice Harbor War-Room battle, and assault The Sluice Citadel.")
            ]
        }
    }
    return {"scenes": scenes}


def build_act1_citadel_climax():
    scenes = {
        "event_citadel_vanguard": {
            "id": "event_citadel_vanguard",
            "steps": [
                say("Citadel Bridge Guard", "veren_sergeant_neutral", "right",
                    "Halt! Margrave Aldric sealed the Twin Floodgate deck. Even Captain Henrik stepped down rather than defy his writ!"),
                say("Tomas", "tomas_determined", "left",
                    "Then stand aside like he did — we're here to open the locks, not burn the gatehouse."),
                say("Citadel Bridge Guard", "veren_sergeant_neutral", "right",
                    "Orders are orders! Halberds forward — hold the bridge arch!"),
                {"type": "start_battle", "encounter_id": "citadel_gate_clash"}
            ]
        },
        "event_citadel_climax": {
            "id": "event_citadel_climax",
            "steps": [
                {"type": "jump_if_flag", "flag": "citadel_ram_won", "scene": "before_nadia_duel"},
                shake(7.0, 0.30),
                sfx("hit_heavy"),
                say("Margrave Aldric", "aldric_stern", "right",
                    "Roll out the Iron Sluice-Ram! Drive these coastal trespassers off the outer causeway before they touch my lock-wheel!"),
                say("Tomas", "tomas_determined", "left",
                    "That armored ram fills the whole stone arch — if it pushes us back off the bridge deck, we lose the approach!"),
                say("Bram", "bram_stern", "right",
                    "Every blade we brought — together! Smash the ram's iron wheel-chocks before it clears the bridge!"),
                {"type": "start_battle", "encounter_id": "citadel_ram_boss"}
            ]
        },
        "before_nadia_duel": {
            "id": "before_nadia_duel",
            "steps": [
                say("Nadia", "nadia_troubled", "right",
                    "Stop here, Tomas. Aldric is behind that upper arch with his wax seal still resting beside the charter."),
                say("Tomas", "tomas_determined", "left",
                    "He just rolled an iron siege ram at our own floodgate gears, Nadia. Even Henrik threw down his coat rather than enforce a winter lock-out."),
                say("Nadia", "nadia_troubled", "right",
                    "I know! I argued with him for an hour when I read that frost clause. His upland granaries are half empty — he's terrified of bread riots inland."),
                say("Nadia", "nadia_determined", "right",
                    "Two barges of coastal salt buy forty carts of valley wheat. If you storm that courtyard like conquerors, his lords burn the parchment and march three regiments in April."),
                say("Tomas", "tomas_neutral", "left",
                    "Look over the stone rail at the channel, Nadia. Fishing skiffs from Oakhaven, Mire, and Highbridge — not a single fire-arrow among them."),
                choice("How do you answer Nadia before steel is drawn?", [
                    {"label": "We don't surrender the canal keys to buy one winter's flour.", "next_scene": "nadia_parley_keys"},
                    {"label": "Then walk beside all of us and write terms neither side can break.", "next_scene": "nadia_parley_equal"}
                ])
            ]
        },
        "nadia_parley_keys": {
            "id": "nadia_parley_keys",
            "steps": [
                flag("nadia_parley_keys", True),
                flag("nadia_parley_equal", False),
                say("Tomas", "tomas_determined", "left",
                    "If Oakhaven signs away the floodgate keys today, every bad harvest inland becomes our famine tomorrow. Neighbors trade — they don't kneel."),
                say("Nadia", "nadia_troubled", "right",
                    "Easy to say in October while the sea still yields mackerel. What happens when January gales shut the bay and Aldric remembers who broke his ram?"),
                sfx("steel_draw"),
                say("Nadia", "nadia_determined", "right",
                    "Big promises come cheap until steel bites. Show me your hands won't shake when winter hits, Tomas — raise your boat-hook."),
                say("Tomas", "tomas_warm", "left",
                    "Just like when we were ten on the Oakhaven seawall. Whoever yields first listens to the other."),
                {"type": "start_duel", "duel_id": "duel_nadia_walkway"}
            ]
        },
        "nadia_parley_equal": {
            "id": "nadia_parley_equal",
            "steps": [
                flag("nadia_parley_equal", True),
                flag("nadia_parley_keys", False),
                say("Tomas", "tomas_warm", "left",
                    "You went up that bridge alone to spare Oakhaven a fight, Nadia. You don't have to bargain alone anymore — three free harbors stand behind you."),
                say("Nadia", "nadia_troubled", "right",
                    "And if I step aside right now and let you face Aldric, can you really hold your nerve when he threatens three regiments in spring?"),
                sfx("steel_draw"),
                say("Nadia", "nadia_determined", "right",
                    "Prove you aren't just the stubborn boy from the lock-house, Tomas. Cross steel with me on this span and show me you're ready."),
                say("Tomas", "tomas_determined", "left",
                    "Fair. No holding back — and when we finish, we walk through that upper arch together."),
                {"type": "start_duel", "duel_id": "duel_nadia_walkway"}
            ]
        },
        "after_duel_nadia": {
            "id": "after_duel_nadia",
            "steps": [
                sfx("bell_toll"),
                say("Nadia", "nadia_troubled", "right",
                    "Hah... you still dip your left shoulder before a low hook. And you still won't budge an inch."),
                say("Tomas", "tomas_warm", "left",
                    "And you still strike like someone who practiced sabre footwork behind the magistrate's orchard wall."),
                {"type": "jump_if_flag", "flag": "nadia_parley_keys", "scene": "after_duel_nadia_keys"},
                {"type": "jump_if_flag", "flag": "nadia_parley_equal", "scene": "after_duel_nadia_equal"},
                {"type": "jump_scene", "scene": "after_duel_nadia_join"}
            ]
        },
        "after_duel_nadia_keys": {
            "id": "after_duel_nadia_keys",
            "steps": [
                say("Nadia", "nadia_neutral", "right",
                    "You're right about the lock keys, Tomas. Trading them for one winter's wheat only invites another padlock next October."),
                {"type": "jump_scene", "scene": "after_duel_nadia_join"}
            ]
        },
        "after_duel_nadia_equal": {
            "id": "after_duel_nadia_equal",
            "steps": [
                say("Nadia", "nadia_neutral", "right",
                    "You kept your word — you didn't swing to drive me off the bridge, and you didn't leave me bargaining in Aldric's shadow alone."),
                {"type": "jump_scene", "scene": "after_duel_nadia_join"}
            ]
        },
        "after_duel_nadia_join": {
            "id": "after_duel_nadia_join",
            "steps": [
                say("Nadia", "nadia_neutral", "right",
                    "I was terrified Oakhaven would freeze if I let you fight, Tomas. Seeing all those harbor sails down there — maybe I underestimated our neighbors."),
                say("Tomas", "tomas_warm", "left",
                    "Aldric needs preserved fish and Mire salt; we need upland wheat. Walk through that upper gate with me and write terms both sides can survive."),
                say("Nadia", "nadia_determined", "right",
                    "Agreed. And this time I'm reading every clause aloud before any wax hits parchment."),
                recruit("nadia", True),
                obj("Ascend to the Upper Gatehouse Courtyard and negotiate the Compact with Margrave Aldric.")
            ]
        },
        "event_final_council": {
            "id": "event_final_council",
            "steps": [
                say("Margrave Aldric", "aldric_neutral", "right",
                    "A lock-keeper's apprentice, a magistrate's daughter, and half the craftspeople of the Brine Coast standing in my courtyard."),
                say("Margrave Aldric", "aldric_stern", "right",
                    "You broke my boom-chain and wrecked my sluice-ram, yet you stopped outside my granary doors without lighting a single torch. Explain."),
                say("Tomas", "tomas_determined", "left",
                    "Burning upland wheat doesn't feed Oakhaven, Margrave. Open the Twin Floodgates at the old two-crown rate and drop the annexation writ."),
                say("Margrave Aldric", "aldric_stern", "right",
                    "Easy words for harbor folk. Two droughts ruined Veren's barley. If I surrender the tolls tonight, how do I keep my own mountain towns from starving in January?"),
                say("Nadia", "nadia_determined", "left",
                    "That's why we brought a counter-offer, Lord Aldric. Tomas — tell him what the three harbors are willing to pledge."),
                choice("What concrete concession do you offer Veren?", [
                    {"label": "Pledge fixed-rate Mire salt & winter fish convoys upriver", "next_scene": "aldric_concession_salt"},
                    {"label": "Offer a joint harbor-and-Veren watch auditing every lock", "next_scene": "aldric_concession_watch"}
                ])
            ]
        },
        "aldric_concession_salt": {
            "id": "aldric_concession_salt",
            "steps": [
                flag("compact_policy", "salt_convoy"),
                say("Tomas", "tomas_determined", "left",
                    "Mire's curing pans are drained and working. All three harbors will ship winter salt and smoked mackerel upriver at cost — in exchange for fair wheat rates."),
                say("Margrave Aldric", "aldric_neutral", "right",
                    "Fixed winter salt at cost... that would keep three inland baronies fed through February without squeezing my treasury."),
                say("Nadia", "nadia_determined", "left",
                    "And every toll receipt stays in an open public ledger at Bellwater Keep so neither council can rig prices behind closed doors."),
                {"type": "jump_scene", "scene": "aldric_final_seal"}
            ]
        },
        "aldric_concession_watch": {
            "id": "aldric_concession_watch",
            "steps": [
                flag("compact_policy", "joint_watch"),
                say("Tomas", "tomas_determined", "left",
                    "Keep two inland auditors beside our harbor lock-keepers at every tide. Open books, two crowns a hull, and winter grain barges move unmolested."),
                say("Margrave Aldric", "aldric_neutral", "right",
                    "Joint watch at the sluices... my lords couldn't call that surrender, and your towns wouldn't kneel to a Veren bailiff."),
                say("Nadia", "nadia_determined", "left",
                    "We'll pair it with a guaranteed salt-for-wheat winter exchange signed by Oakhaven, Highbridge, and Mire together."),
                {"type": "jump_scene", "scene": "aldric_final_seal"}
            ]
        },
        "aldric_final_seal": {
            "id": "aldric_final_seal",
            "steps": [
                say("Margrave Aldric", "aldric_stern", "right",
                    "My upland barons will call me soft for signing on the outer bridge with half a harbor fleet staring up my walls."),
                say("Tomas", "tomas_determined", "left",
                    "Your barons eat salt-cured fish in February too, Margrave. They'll thank you when the winter wagons actually arrive instead of burning on a toll road."),
                say("Margrave Aldric", "aldric_neutral", "right",
                    "Ten years ago the three harbors couldn't agree on the paint for a channel buoy. Now you bring me a unified fleet and an honest ledger."),
                say("Margrave Aldric", "aldric_stern", "right",
                    "Very well. Bring the wax, Lady Nadia. We sign before high tide — and history will see whether free harbors can keep their word."),
                sfx("bell_toll"),
                {"type": "show_ending"}
            ]
        }
    }
    return {"scenes": scenes}


def build_companions_recruitment():
    scenes = {
        "recruit_maren_keep": {
            "id": "recruit_maren_keep",
            "steps": [
                say("Maren", "maren_neutral", "right",
                    "You actually lit the old chimneys out at Bellwater Keep? My sister can handle the Oakhaven taproom — someone has to keep thirty stubborn sailors fed."),
                say("Tomas", "tomas_warm", "left",
                    "Bram's been trying to boil salt cod in a helmet, Maren. We need you badly."),
                say("Maren", "maren_determined", "right",
                    "Lord help his stomach. Pack my copper kettle and my heavy ladle — I'll meet you inside the Abbey Hall."),
                recruit("maren", True)
            ]
        },
        "recruit_pietro": {
            "id": "recruit_pietro",
            "steps": [
                say("Pietro", "pietro_neutral", "right",
                    "Veren's toll-men cracked my oak axle trying to seize seasoned cedar keel-planks. You the Oakhaven lock-hand rallying Bellwater Keep?"),
                say("Tomas", "tomas_warm", "left",
                    "Yes. Veren's river galleys are bottling up the coves — we need a shoal-draft sloop that can out-tack them."),
                say("Pietro", "pietro_neutral", "right",
                    "Hmph. Before I haul my tools out to a damp rock, tell me straight: you planning to burn merchant boats, or keep the channel open?"),
                choice("What do you tell Pietro?", [
                    {"label": "Open the channel for honest hulls — the Bellwater slipway is yours.", "next_scene": "recruit_pietro_yes"},
                    {"label": "Keep your timber off the road until dusk.", "action": "close"}
                ])
            ]
        },
        "recruit_pietro_yes": {
            "id": "recruit_pietro_yes",
            "steps": [
                say("Pietro", "pietro_determined", "right",
                    "Good answer. Clear the barnacles off Bellwater's dry-dock and I'll rig you a sloop fast enough to make Veren captains weep."),
                say("Bram", "bram_warm", "right",
                    "Just leave room on the tiller bench for a man with bad knees this time, Pietro."),
                recruit("pietro", True)
            ]
        },
        "recruit_clara": {
            "id": "recruit_clara",
            "steps": [
                say("Clara", "clara_neutral", "right",
                    "Bravery without tide-charts gets honest crews grounded on sandbars, Tomas. I spent six years sounding every channel along this cape."),
                say("Clara", "clara_neutral", "right",
                    "Tell me one thing before I unroll my soundings: when Veren blinks and asks for terms, are we raiding their barges or writing a charter?"),
                choice("How do you answer Clara?", [
                    {"label": "Writing a fair charter — every chart you draw keeps blood off the quays.", "next_scene": "recruit_clara_yes"},
                    {"label": "We'll settle terms once the causeway stops burning.", "next_scene": "recruit_clara_yes"}
                ])
            ]
        },
        "recruit_clara_yes": {
            "id": "recruit_clara_yes",
            "steps": [
                say("Clara", "clara_determined", "right",
                    "Good. Clear the dust off that six-foot oak table inside the Abbey Hall. Bring me reports from every cove and I'll map where Veren's blockade is thin."),
                say("Tomas", "tomas_warm", "left",
                    "The hall table is yours, Clara. Glad to have steady charts behind us."),
                recruit("clara", True)
            ]
        },
        "recruit_dario": {
            "id": "recruit_dario",
            "steps": [
                say("Dario", "dario_neutral", "right",
                    "Veren's quartermaster put fifty silver crowns on my workbench Monday and ordered forty heavy padlock chains for Oakhaven's locks."),
                say("Dario", "dario_determined", "right",
                    "I loaded my anvil onto a mule before dawn instead. Still don't know if fighting Veren is smart — I only know I won't forge harbor shackles."),
                say("Tomas", "tomas_determined", "left",
                    "Bellwater Keep has an old east courtyard hearth waiting for bellows. Fire it up for the free coast, Dario."),
                say("Dario", "dario_neutral", "right",
                    "Salt wind rusts bad iron overnight. Promise me dry oak charcoal and honest work — no ornamental lordly breastplates."),
                say("Tomas", "tomas_warm", "left",
                    "Just boat-hooks, adzes, lock-pins, and whatever keeps our neighbors standing."),
                say("Dario", "dario_determined", "right",
                    "Now you're talking a smith's language. I'll have the courtyard forge glowing before sundown."),
                recruit("dario", True)
            ]
        },
        "recruit_goran": {
            "id": "recruit_goran",
            "steps": [
                say("Goran", "goran_neutral", "right",
                    "Word reached the quarry that Bellwater's east sea-wall is losing mortar to the swell. Shame watching sixty-year limestone slide into the bay."),
                say("Goran", "goran_neutral", "right",
                    "One question before I carry my mallets across that bridge: you want hasty mud-patch walls for a week, or dry-fitted blocks built to outlast winter?"),
                choice("What do you tell Goran?", [
                    {"label": "Build it to last sixty winters — Bellwater belongs to all three towns.", "next_scene": "recruit_goran_yes"},
                    {"label": "Patch the breach first, then lay every course right.", "next_scene": "recruit_goran_yes"}
                ])
            ]
        },
        "recruit_goran_yes": {
            "id": "recruit_goran_yes",
            "steps": [
                say("Goran", "goran_determined", "right",
                    "Give me dry lime and a quiet corner of the east parapet. Those stones will outlast three Margraves."),
                say("Tomas", "tomas_warm", "left",
                    "Welcome to Bellwater, Goran. Watch the south stairs — two steps rock in high swell."),
                recruit("goran", True)
            ]
        },
        "recruit_elena": {
            "id": "recruit_elena",
            "steps": [
                {"type": "jump_if_flag", "flag": "elena_recruited", "scene": "elena_keep_chat"},
                say("Elena", "elena_neutral", "right",
                    "I've rung Bellwater's bronze tide-bell alone for four winters so fishing boats could find the cut in fog."),
                say("Elena", "elena_determined", "right",
                    "My mother used to say this abbey belongs to whichever harbor needs shelter most. Tonight, that's all three towns."),
                say("Tomas", "tomas_warm", "left",
                    "We'll honor these stones, Elena — and we'd be glad for your tide-chime inside the Hall."),
                flag("elena_recruited", True),
                recruit("elena", False)
            ]
        },
        "elena_keep_chat": {
            "id": "elena_keep_chat",
            "steps": [
                say("Elena", "elena_neutral", "right",
                    "Listen to the courtyard, Tomas. The bronze bell rings warmer when the abbey is full.")
            ]
        },
        "recruit_ines": {
            "id": "recruit_ines",
            "steps": [
                say("Ines", "ines_neutral", "right",
                    "You lot splash loud enough on these dikes to scatter every marsh-heron for three miles. Here about Veren's flooded weir?"),
                say("Tomas", "tomas_determined", "left",
                    "Cracking the three sluice wheels before brackish water kills Mire's salt harvest. Need eyes that know the dry shell-bars."),
                say("Ines", "ines_determined", "right",
                    "My yew bow's strung and I know every Veren picket on the reeds. Keep your feet behind mine."),
                recruit("ines", False)
            ]
        },
        "recruit_matteo": {
            "id": "recruit_matteo",
            "steps": [
                say("Matteo", "matteo_neutral", "right",
                    "Easy — don't swing that hook. I tore Veren's lock-patch off my coat last night."),
                say("Matteo", "matteo_neutral", "right",
                    "Their bailiff ordered my squad to burn Mire's salt sheds if the elders stalled. I don't expect harbor folk to trust an inland uniform."),
                choice("What do you say to Matteo?", [
                    {"label": "A soldier who refuses to burn livelihoods is welcome at Bellwater.", "next_scene": "recruit_matteo_yes"},
                    {"label": "Keep your head down until the canal clears.", "action": "close"}
                ])
            ]
        },
        "recruit_matteo_yes": {
            "id": "recruit_matteo_yes",
            "steps": [
                say("Matteo", "matteo_determined", "right",
                    "Thank you, Tomas. I know every Veren lantern code on the river — put me up in Bellwater's bell-tower."),
                recruit("matteo", False)
            ]
        },
        "recruit_lukas": {
            "id": "recruit_lukas",
            "steps": [
                say("Lukas", "lukas_neutral", "right",
                    "Those inland soldiers jammed oak wedges straight into the brass counterweights! One more spring tide and the whole brick culvert splits."),
                say("Lukas", "lukas_neutral", "right",
                    "Wait — you're an Oakhaven lock-hand? Test question: when the upper sluice jams at flood tide, do you pry the gate or bleed the relief weir first?"),
                choice("How do you answer Lukas?", [
                    {"label": "Bleed the relief weir first — prying under pressure snaps the bronze gears.", "next_scene": "recruit_lukas_yes"},
                    {"label": "Pry the main gate straight up with an iron lever.", "next_scene": "recruit_lukas_wrong"}
                ])
            ]
        },
        "recruit_lukas_wrong": {
            "id": "recruit_lukas_wrong",
            "steps": [
                say("Lukas", "lukas_neutral", "right",
                    "Pry under full flood pressure?! That's how you shear forty teeth off a brass wheel and drown the lower lock. Think it over and talk to me again.")
            ]
        },
        "recruit_lukas_yes": {
            "id": "recruit_lukas_yes",
            "steps": [
                say("Lukas", "lukas_determined", "right",
                    "Hah! Somebody along this coast actually listened to their uncle. Hand me my spanner and show me Bellwater's cistern — we'll need real engineering at the Citadel."),
                say("Tomas", "tomas_warm", "left",
                    "Glad to have you, Lukas. The abbey rain-cistern hasn't been greased in four winters."),
                recruit("lukas", False)
            ]
        },
        "recruit_rosa": {
            "id": "recruit_rosa",
            "steps": [
                say("Rosa", "rosa_neutral", "right",
                    "Ten crowns a hull just to ferry Highbridge wheat across our own bridge. My olive press sat idle all week while bakers scraped empty bins."),
                say("Rosa", "rosa_neutral", "right",
                    "Wait — you're the Oakhaven crew rallying Bellwater? Don't forget Highbridge isn't just piers. Half our families tend those hillside olive terraces."),
                say("Tomas", "tomas_warm", "left",
                    "We're fighting for the orchards as much as the fishing boats, Rosa. Open locks mean your autumn olive oil moves free to Oakhaven and Mire too."),
                say("Rosa", "rosa_determined", "right",
                    "Now that sounds like a coast worth feeding. Let me grab my ash staff and starter dough — nobody holds a pier straight on an empty belly."),
                recruit("rosa", False)
            ]
        },
        "recruit_farid": {
            "id": "recruit_farid",
            "steps": [
                say("Farid", "farid_neutral", "right",
                    "Monopolies ruin spice margins and put nervous spearmen on my bridge steps. Before I pack my stall for Bellwater, answer one merchant's question."),
                say("Farid", "farid_neutral", "right",
                    "When your shiny new coastal charter passes, what's the harbor tariff — free charity that lets the locks crumble, or a fair upkeep rate?"),
                choice("What do you tell Farid?", [
                    {"label": "Two crowns a hull in an open public ledger — zero Veren stamps.", "next_scene": "recruit_farid_yes"},
                    {"label": "Zero tolls forever — locks can repair themselves on goodwill.", "next_scene": "recruit_farid_wrong"}
                ])
            ]
        },
        "recruit_farid_wrong": {
            "id": "recruit_farid_wrong",
            "steps": [
                say("Farid", "farid_neutral", "right",
                    "Goodwill doesn't buy oak planks or bronze bolts when winter storms crack a lock-sill. Come back when you've got numbers that keep a harbor standing.")
            ]
        },
        "recruit_farid_yes": {
            "id": "recruit_farid_yes",
            "steps": [
                say("Farid", "farid_determined", "right",
                    "Now that is a figure a businessman can trust. My cutlass, my scales, and four crates of dry bandages will be in your courtyard by dusk."),
                say("Tomas", "tomas_warm", "left",
                    "Clear a spot beside Rosa's bread table, Farid — Maren will expect fresh pepper by supper."),
                recruit("farid", False)
            ]
        },
        "recruit_tessa": {
            "id": "recruit_tessa",
            "steps": [
                say("Tessa", "tessa_neutral", "right",
                    "Six bruised ribs and two split knuckles stitched since Tuesday — all from Veren halberd butts on the bridge steps. Taking wounded at Bellwater?"),
                say("Tomas", "tomas_warm", "left",
                    "Always. And there's a sunlit limestone terrace beside the cloister begging for rosemary beds if you'll come with us, Tessa."),
                say("Tessa", "tessa_determined", "right",
                    "Give me a minute to pack my herb-censer and clean linen. Someone has to keep you reckless lot standing."),
                recruit("tessa", False)
            ]
        },
        "recruit_noemi": {
            "id": "recruit_noemi",
            "steps": [
                say("Noemi", "noemi_neutral", "right",
                    "Need a pilot who can slip a flat-bottom skiff under Veren lantern-barges in dead fog? I've been waiting all month for someone to push back."),
                say("Tomas", "tomas_warm", "left",
                    "Tie up at Bellwater Keep's pier, Noemi. With your boat linking the coves, Veren can never isolate one town again."),
                say("Noemi", "noemi_determined", "right",
                    "Done. Find me down on Bellwater's stone pier whenever you need a fast crossing."),
                recruit("noemi", False)
            ]
        },
        "recruit_henrik_citadel": {
            "id": "recruit_henrik_citadel",
            "steps": [
                say("Captain Henrik", "henrik_neutral", "right",
                    "Easy, Tomas. My Veren coat is folded on the wall behind me. I handed my commission back to Aldric twenty minutes ago."),
                say("Tomas", "tomas_neutral", "left",
                    "What pushed you over the line inside the gatehouse, Captain?"),
                say("Captain Henrik", "henrik_stern", "right",
                    "Aldric's council drafted a writ sealing the Twin Floodgates through frost until Oakhaven kneels. I swore to guard trade roads — not starve harbor children."),
                say("Tomas", "tomas_determined", "left",
                    "Nadia's still up on the center bridge trying to talk him down. Walk through that arch beside us, Henrik."),
                say("Captain Henrik", "henrik_determined", "right",
                    "You held your temper and your ground on Highbridge Span. Today my partisan stands for the Brine Coast."),
                recruit("henrik", True)
            ]
        }
    }
    return {"scenes": scenes}


def build_keep_hearth_banter():
    """Rich, warm, grounded fireside & craft conversations for all 18 companions in Bellwater Keep."""
    scenes = {
        "banter_dario_chains": {
            "id": "banter_dario_chains",
            "steps": [
                say("Dario", "dario_neutral", "right",
                    "Every time a Veren quartermaster inspects my anvil, he talks like iron has no memory — like a shackle and a hinge are the same metal."),
                say("Tomas", "tomas_neutral", "left",
                    "Leaving your own shop behind on Sluice-Gate Road couldn't have been easy, Dario."),
                say("Dario", "dario_determined", "right",
                    "My grandfather forged the brass hinges on Oakhaven's canal doors sixty years back. I wasn't about to forge the chains that strangled them."),
                say("Tomas", "tomas_warm", "left",
                    "When this settles, three harbors will need fresh hinges for every lock on the coast. You'll have honest work for ten years."),
                say("Dario", "dario_neutral", "right",
                    "Hah — just make sure Clara writes that down in the harbor compact.")
            ]
        },
        "banter_dario_craft": {
            "id": "banter_dario_craft",
            "steps": [
                say("Dario", "dario_neutral", "right",
                    "Pietro gripes when my sparks drift near his pine pitch, and Goran gripes when my hammer rattles his fresh mortar."),
                say("Tomas", "tomas_warm", "left",
                    "Sounds like every workshop alley back in Oakhaven."),
                say("Dario", "dario_determined", "right",
                    "Better. Yesterday Pietro turned me a new ash haft, and Goran fitted a slate wind-hood over my chimney. Best neighbors I've ever had.")
            ]
        },
        "banter_maren_oakhaven": {
            "id": "banter_maren_oakhaven",
            "steps": [
                say("Maren", "maren_neutral", "right",
                    "Pietro's flour skiff slipped into Oakhaven last evening under sea-mist, so the harbor ovens are smoking again. Half the wharf cheered."),
                say("Tomas", "tomas_warm", "left",
                    "Did Veren's garrison bother your sister at the Lantern and Rope after you came up here?"),
                say("Maren", "maren_neutral", "right",
                    "Not once. Even the inland levy boys know better than to start trouble where they buy their supper."),
                say("Maren", "maren_neutral", "right",
                    "Funny thing, Tomas — half those young guards are just farm-hands from Veren's dry hills who signed on for three warm meals a day.")
            ]
        },
        "banter_maren_nadia": {
            "id": "banter_maren_nadia",
            "steps": [
                say("Maren", "maren_neutral", "right",
                    "Remember when you and Nadia were ten and tried to patch the magistrate's leaky skiff with olive-press wax?"),
                say("Tomas", "tomas_warm", "left",
                    "She swore it would hold till dusk. We sank ten yards off the jetty in knee-deep silt."),
                say("Maren", "maren_neutral", "right",
                    "And she hauled every soaked flour bag back up the stone steps herself so her father wouldn't blame you. Don't forget who she is, Tomas."),
                say("Tomas", "tomas_determined", "left",
                    "I haven't forgotten, Maren. She's trying to carry three harbors alone again — we just have to show her she doesn't have to.")
            ]
        },
        "banter_bram_tugboat": {
            "id": "banter_bram_tugboat",
            "steps": [
                say("Bram", "bram_warm", "right",
                    "Thirty years towing grain barges through the Oakhaven cut, and only wrecked my knee once — slipping on a stray mackerel in ninety-four."),
                say("Tomas", "tomas_warm", "left",
                    "You told Sera last week you got it fighting off a Veren customs cutter."),
                say("Bram", "bram_warm", "right",
                    "Keep your voice down, lad. A retired helmsman is entitled to polish his legends once in a while."),
                say("Bram", "bram_neutral", "right",
                    "Truth is, I watched your uncle run those locks fair through two gales and a lean harvest. Good seeing his brass hook still keeping the cut open.")
            ]
        },
        "banter_bram_nadia": {
            "id": "banter_bram_nadia",
            "steps": [
                say("Bram", "bram_stern", "right",
                    "Don't let Sera's sharp tongue fool you — she misses Nadia too. All of us do."),
                say("Tomas", "tomas_neutral", "left",
                    "Sometimes I wonder if she's right, Bram. What if Veren really marches a full army down the aqueduct in spring?"),
                say("Bram", "bram_neutral", "right",
                    "Armies eat three times a day, Tomas, and Veren's clay roads turn to bog every March. Aldric needs coastal salt as bad as we need his grain."),
                say("Bram", "bram_warm", "right",
                    "Stand firm, keep the towns fed, and don't torch a single granary. That's how you win a peace that holds.")
            ]
        },
        "banter_lukas_charter": {
            "id": "banter_lukas_charter",
            "steps": [
                say("Lukas", "lukas_neutral", "right",
                    "Sixty years back, Oakhaven, Highbridge, and Mire each paid one-third of the bronze castings for the Twin Sluices."),
                say("Lukas", "lukas_neutral", "right",
                    "Veren's old Margrave signed as guarantor for two crowns a hull — just enough to grease the oak doors and pay the watch."),
                say("Tomas", "tomas_determined", "left",
                    "So Veren didn't even build the Citadel locks. Our grandparents paid for them."),
                say("Lukas", "lukas_determined", "right",
                    "Stamped all three town marks right inside the bronze wheel-rims. Remind Aldric of those stamps when you reach his gatehouse.")
            ]
        },
        "banter_lukas_citadel": {
            "id": "banter_lukas_citadel",
            "steps": [
                say("Lukas", "lukas_neutral", "right",
                    "The Twin Floodgates balance on limestone counterweights tucked inside the north pier. Smooth as butter when soldiers aren't jamming iron wedges in them."),
                say("Tomas", "tomas_neutral", "left",
                    "If Aldric rolls a siege ram onto the deck, will the stone arches hold?"),
                say("Lukas", "lukas_determined", "right",
                    "The arches will hold a herd of oxen, lad — protect the brass gear-box. Break his ram before it touches the wheelhouse.")
            ]
        },
        "banter_elena_bell": {
            "id": "banter_elena_bell",
            "steps": [
                say("Elena", "elena_neutral", "right",
                    "They cast Bellwater's bronze bell from melted beacon-braziers after the Great Gale of '62. You can hear it four miles out in thick fog."),
                say("Tomas", "tomas_warm", "left",
                    "Two strokes for rising tide, three strokes for a storm warning."),
                say("Elena", "elena_neutral", "right",
                    "And four steady strokes when all three harbors sit in council together. I never thought I'd live to pull the rope four times.")
            ]
        },
        "banter_elena_winters": {
            "id": "banter_elena_winters",
            "steps": [
                say("Elena", "elena_neutral", "right",
                    "Folks in Oakhaven thought I was odd staying out on a tidal island once the old abbey scholars moved inland."),
                say("Tomas", "tomas_neutral", "left",
                    "Didn't it get lonely when winter storms cut off the stone causeway for a week straight?"),
                say("Elena", "elena_neutral", "right",
                    "Sometimes. Yet every night a fishing skiff answered my fog-bell with a lantern flash from the bay, I knew somebody made it home to supper.")
            ]
        },
        "banter_noemi_books": {
            "id": "banter_noemi_books",
            "steps": [
                say("Noemi", "noemi_neutral", "right",
                    "Look at these toll slips I pulled off Highbridge Wharf. Veren collected four thousand crowns in six weeks — and spent under two hundred on lock upkeep."),
                say("Tomas", "tomas_determined", "left",
                    "The rest went straight inland to buy barley from southern barons at double rate."),
                say("Noemi", "noemi_determined", "right",
                    "Set those receipts right on Aldric's desk when you reach the Citadel. Even his own captains won't defend rigged books.")
            ]
        },
        "banter_noemi_fog": {
            "id": "banter_noemi_fog",
            "steps": [
                say("Noemi", "noemi_neutral", "right",
                    "Trick to rowing past a Veren cutter in coastal fog? Wrap your oar-locks in oiled wool and count six heartbeats between strokes."),
                say("Tomas", "tomas_warm", "left",
                    "Sounds like you practiced that long before the blockade started."),
                say("Noemi", "noemi_determined", "right",
                    "A pilot has to know every cove on her own shore, Tomas. Be glad I'm ferrying grain for Bellwater instead of racing you.")
            ]
        },
        "banter_pietro_boats": {
            "id": "banter_pietro_boats",
            "steps": [
                say("Pietro", "pietro_neutral", "right",
                    "Veren builds tall-sided river galleys — grand from a stone bridge, miserable in coastal chop. They wallow like tubs once they hit salt swell."),
                say("Tomas", "tomas_warm", "left",
                    "While your shallow-keeled sloop slips straight across the shoal markers."),
                say("Pietro", "pietro_determined", "right",
                    "Eighteen inches of draft and twin lateen yards. We can tack right up to their boom-chain before their helmsman finishes shouting.")
            ]
        },
        "banter_pietro_bram": {
            "id": "banter_pietro_bram",
            "steps": [
                say("Pietro", "pietro_neutral", "right",
                    "Bram tells everybody I plane my planks too thin, yet whose boat did he borrow every autumn to race the Highbridge regatta?"),
                say("Tomas", "tomas_warm", "left",
                    "He won twice in your cedar skiff, didn't he?"),
                say("Pietro", "pietro_determined", "right",
                    "Three times. And he still owes me two jugs of rosemary cider from ninety-eight.")
            ]
        },
        "banter_rosa_olives": {
            "id": "banter_rosa_olives",
            "steps": [
                say("Rosa", "rosa_neutral", "right",
                    "My grandmother planted those silver-leaf groves above Highbridge right after the sixty-year charter was signed."),
                say("Tomas", "tomas_neutral", "left",
                    "Did Veren's garrison damage the trees when they marched in?"),
                say("Rosa", "rosa_determined", "right",
                    "Captain Henrik posted orders fining any soldier who cut a fruit bough for campfires. Say what you will about his coat, the man respects an orchard.")
            ]
        },
        "banter_rosa_maren": {
            "id": "banter_rosa_maren",
            "steps": [
                say("Rosa", "rosa_neutral", "right",
                    "Maren runs the copper broth kettle inside the hall, and I run the stone bread-oven out here. Not a single sharp word between us."),
                say("Tomas", "tomas_warm", "left",
                    "I noticed the watch lines up ten minutes early whenever the breeze blows west."),
                say("Rosa", "rosa_neutral", "right",
                    "Warm rosemary crust and bean soup hold a garrison together better than brass trumpets, Tomas.")
            ]
        },
        "banter_farid_trade": {
            "id": "banter_farid_trade",
            "steps": [
                say("Farid", "farid_neutral", "right",
                    "You know what built the Brine Coast, Tomas? Not crowns — honest scales, dry warehouses, and neighbors who keep a handshake at low tide."),
                say("Tomas", "tomas_warm", "left",
                    "I saw you slipping extra salt packets into the Oakhaven relief crates without writing them on the bill."),
                say("Farid", "farid_determined", "right",
                    "Quiet — don't ruin my reputation as a hard bargainer. Call it keeping future customers alive through winter.")
            ]
        },
        "banter_tessa_mail": {
            "id": "banter_tessa_mail",
            "steps": [
                say("Tessa", "tessa_neutral", "right",
                    "Before the blockade I walked herb satchels between Oakhaven and Highbridge twice a week. Learned every dry stone stile along the olive ridge."),
                say("Tomas", "tomas_warm", "left",
                    "That's how you slipped past Veren's bridge guards with bandages for the dockhands."),
                say("Tessa", "tessa_determined", "right",
                    "Their iron boots are too clumsy for terraced walls. By the time a sentry turns around, I'm two olive rows down.")
            ]
        },
        "banter_tessa_sera": {
            "id": "banter_tessa_sera",
            "steps": [
                say("Tessa", "tessa_neutral", "right",
                    "Sera's got the quickest wrist with a braided sling I've seen since the harbor fairs. Clipped a pine cone off the east wall at forty paces."),
                say("Tomas", "tomas_warm", "left",
                    "She used to practice by knocking gull feathers off Bram's cap when he napped on the jetty."),
                say("Tessa", "tessa_neutral", "right",
                    "Good thing I keep plenty of sage poultices handy if she ever aims an inch low.")
            ]
        },
        "banter_goran_stone": {
            "id": "banter_goran_stone",
            "steps": [
                say("Goran", "goran_neutral", "right",
                    "Good coastal limestone breathes with salt air — cut it along the grain and lay it dry-fitted where winter spray hits hardest."),
                say("Tomas", "tomas_warm", "left",
                    "My uncle always said the Oakhaven seawall stood sixty winters because masons didn't rush the base course."),
                say("Goran", "goran_determined", "right",
                    "Same with a harbor charter, boy. Lay the footing crooked in a hurry and the whole wall buckles come first frost.")
            ]
        },
        "banter_goran_tide": {
            "id": "banter_goran_tide",
            "steps": [
                say("Goran", "goran_neutral", "right",
                    "Watched last night's spring tide crest the causeway steps. Water stopped three inches below my new curb-stone — dry as toast."),
                say("Tomas", "tomas_warm", "left",
                    "Then Bellwater Keep isn't going anywhere."),
                say("Goran", "goran_neutral", "right",
                    "Not unless the ocean itself decides to move inland.")
            ]
        },
        "banter_ines_marsh": {
            "id": "banter_ines_marsh",
            "steps": [
                say("Ines", "ines_neutral", "right",
                    "Outsiders stare at Mire and see mud. Underneath sit twelve miles of solid shell-bar if you know how to read wind ripples."),
                say("Tomas", "tomas_warm", "left",
                    "Saved us from stepping straight into a six-foot brine sinkhole."),
                say("Ines", "ines_determined", "right",
                    "Wait till Clara pins my soundings to the war table. Veren's flatboats won't dare chase our skiffs into Mire again.")
            ]
        },
        "banter_ines_signals": {
            "id": "banter_ines_signals",
            "steps": [
                say("Ines", "ines_neutral", "right",
                    "Veren pickets hoist blue pennants when the road's quiet and yellow when a supply barge pulls out of Highbridge."),
                say("Tomas", "tomas_determined", "left",
                    "Matteo read the exact same code from the bell-tower."),
                say("Ines", "ines_neutral", "right",
                    "Good man, Matteo. Quiet as a marsh heron once he sheds that heavy coat.")
            ]
        },
        "banter_matteo_badge": {
            "id": "banter_matteo_badge",
            "steps": [
                say("Matteo", "matteo_neutral", "right",
                    "I grew up forty miles inland in a dry barley valley, Tomas. Half my patrol thought coastal towns were hoarding silver."),
                say("Tomas", "tomas_neutral", "left",
                    "What changed your mind?"),
                say("Matteo", "matteo_neutral", "right",
                    "Watching an old salt-raker in Mire scoop wet brine off a flooded dike bare-handed so her grandkids could trade for flour. Nobody's hoarding silver down here."),
                say("Tomas", "tomas_warm", "left",
                    "Glad you're up in our bell-tower, Matteo. Both valleys deserve better than rumors.")
            ]
        },
        "banter_matteo_henrik": {
            "id": "banter_matteo_henrik",
            "steps": [
                say("Matteo", "matteo_neutral", "right",
                    "If anyone in Veren's garrison still listens to conscience, it's Captain Henrik. He paid out of his own pouch when recruits broke a baker's cart."),
                say("Tomas", "tomas_warm", "left",
                    "Maren noticed the same thing back in Oakhaven. He hates this blockade almost as much as we do."),
                say("Matteo", "matteo_determined", "right",
                    "Don't hold back if you cross blades with him, Tomas — he respects honesty over obedience.")
            ]
        }
    }
    scenes.update(build_pair_vignettes())
    return {"scenes": scenes}


def build_coastal_townsfolk_and_chronicles():
    scenes = {
        "keep_council_tier2": {
            "id": "keep_council_tier2",
            "steps": [
                sfx("bell_toll"),
                flag("tier2_council_seen", True),
                say("Clara", "clara_determined", "right",
                    "Seven companions under Bellwater's roof, Tomas. Look out the arch — banners on the sea-wall and lanterns burning down the stone pier."),
                say("Tomas", "tomas_warm", "left",
                    "Doesn't feel like a forgotten abbey anymore. Folks are laughing while they mend nets in the yard."),
                say("Bram", "bram_warm", "right",
                    "Oakhaven's elders even sent a skiff across with dried figs and a note asking when the next grain run sails."),
                say("Sera", "sera_warm", "right",
                    "Wish Nadia could see this courtyard tonight. She'd see the coast isn't waiting for Veren to save us.")
            ]
        },
        "keep_council_tier3": {
            "id": "keep_council_tier3",
            "steps": [
                sfx("bell_toll"),
                say("Elena", "elena_neutral", "right",
                    "Hear that bronze chime, Tomas? Thirteen trades from three harbors working side by side — smithy, bakery, slipway, clinic, and chandlery."),
                say("Clara", "clara_determined", "right",
                    "Margrave Aldric can't dismiss Bellwater as a dockyard mob anymore. This courtyard is the Free Coast in miniature."),
                say("Tomas", "tomas_determined", "left",
                    "Good. When we stand beneath the Twin Floodgates, we won't be begging — we'll be offering an honest peace."),
                say("Bram", "bram_warm", "right",
                    "Here's to every stubborn hand along this shoreline.")
            ]
        },
        "oakhaven_dock_council": {
            "id": "oakhaven_dock_council",
            "steps": [
                say("Bram", "bram_neutral", "right",
                    "Notice how quiet Oakhaven's lock-house looks without your uncle's oil lamp in the upper sill?"),
                say("Tomas", "tomas_neutral", "left",
                    "He taught me every brass tooth on those gears before he passed. Said a lock-keeper's job is letting water and neighbors pass fair."),
                say("Sera", "sera_warm", "right",
                    "Then you're keeping his word today, Tomas. Come on — the tide's turning.")
            ]
        },
        "highbridge_evening_watch": {
            "id": "highbridge_evening_watch",
            "steps": [
                say("Highbridge Grocer", "highbridge_grocer_neutral", "right",
                    "Friday market used to stay lit till midnight — olive wagons from the hills trading straight with salt skiffs from Mire."),
                say("Highbridge Grocer", "highbridge_grocer_neutral", "right",
                    "Now Veren rings curfew at dusk and fines anyone carrying flour over two pounds without a bailiff stamp."),
                say("Tomas", "tomas_determined", "left",
                    "Hold on a little longer. Once the Citadel floodgates open at two crowns a hull, Friday market comes back.")
            ]
        },
        "citadel_eve_camp": {
            "id": "citadel_eve_camp",
            "steps": [
                say("Tomas", "tomas_neutral", "left",
                    "Can't sleep either, Bram?"),
                say("Bram", "bram_warm", "right",
                    "Never could the night before a rough channel run. Less so when half our friends are whetting steel for a fortress wall."),
                say("Tomas", "tomas_neutral", "left",
                    "What if Nadia stands right in front of Aldric's gatehouse door tomorrow and refuses to move?"),
                say("Bram", "bram_neutral", "right",
                    "Then you talk to her like the friend who pulled her out of Oakhaven silt when you were ten. Don't swing in anger, lad."),
                say("Sera", "sera_warm", "right",
                    "And remember you aren't carrying Oakhaven alone anymore. We're right behind you on that bridge."),
                say("Tomas", "tomas_warm", "left",
                    "Thanks, both of you. Get some rest — we sail on the morning tide.")
            ]
        },
        "henrik_keep_reflection": {
            "id": "henrik_keep_reflection",
            "steps": [
                say("Captain Henrik", "henrik_neutral", "right",
                    "Twenty-two years in Veren's coat, and I never pictured taking supper in a coastal abbey beside the lad who broke my padlock."),
                choice("Talk with Captain Henrik:", [
                    {"label": "Ask about Maren's rosemary broth and the old watch", "next_scene": "henrik_keep_watch_talk"},
                    {"label": "Join Henrik and Matteo talking about Veren's badge", "next_scene": "pair_henrik_matteo", "require_recruited": "matteo"},
                    {"label": "Rest easy, Captain", "action": "close"}
                ])
            ]
        },
        "henrik_keep_watch_talk": {
            "id": "henrik_keep_watch_talk",
            "steps": [
                say("Tomas", "tomas_warm", "left",
                    "Maren saved you the corner bowl with extra rosemary crust. She still remembers you paying silver for your levies' bread."),
                say("Captain Henrik", "henrik_neutral", "right",
                    "A soldier who steals from the baker deserves to march hungry. Margrave Aldric forgot that simple rule when the upland harvest failed."),
                say("Tomas", "tomas_determined", "left",
                    "Once the Compact is signed, the three harbors will need a watch captain both sides trust. Think about it, Henrik."),
                say("Captain Henrik", "henrik_determined", "right",
                    "Let's finish at the Citadel first, lock-keeper. Then we'll talk about new badges.")
            ]
        }
    }
    return {"scenes": scenes}


def write_json(filename, data):
    path = os.path.join(DLG_DIR, filename)
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
    words = 0
    boxes = 0
    for sc in data["scenes"].values():
        for st in sc["steps"]:
            if st.get("type") == "say":
                boxes += 1
                words += len(st["text"].split())
    print(f"Wrote {filename}: {len(data['scenes'])} scenes, {boxes} boxes, {words} words")
    return words


def main():
    total = 0
    total += write_json("act1_road_and_keep.json", build_act1_road_and_keep())
    total += write_json("act1_salt_and_highbridge.json", build_act1_salt_and_highbridge())
    total += write_json("act1_citadel_climax.json", build_act1_citadel_climax())
    total += write_json("companions_recruitment.json", build_companions_recruitment())
    total += write_json("keep_hearth_banter.json", build_keep_hearth_banter())
    total += write_json("coastal_chronicles.json", build_coastal_townsfolk_and_chronicles())

    with open(os.path.join(DLG_DIR, "opening_oakhaven.json"), encoding="utf-8") as f:
        op = json.load(f)
    op_w = sum(len(st["text"].split()) for sc in op["scenes"].values() for st in sc["steps"] if st.get("type") == "say")
    print(f"Existing opening_oakhaven.json: {len(op['scenes'])} scenes, {op_w} words")
    print(f"GRAND TOTAL SPOKEN DIALOGUE: {total + op_w} words")


if __name__ == "__main__":
    main()
