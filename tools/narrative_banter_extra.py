#!/usr/bin/env python3
"""
Phase 3 Companion-to-Companion Keep Hearth Vignettes & Expanded Character Depth for Bellwater.
Every box strictly <= 30 words, zero [i] stage directions, warm human Mediterranean harbor voices.
"""


def say(speaker, portrait, side, text):
    words = text.split()
    assert len(words) <= 30, f"Box too long ({len(words)} words) for {speaker}: {text}"
    assert "[i]" not in text.lower() and "[/i]" not in text.lower(), f"Stage direction in {text}"
    return {"type": "say", "speaker": speaker, "portrait": portrait, "side": side, "text": text}


def build_pair_vignettes():
    return {
        "pair_bram_pietro": {
            "id": "pair_bram_pietro",
            "steps": [
                say("Pietro", "pietro_neutral", "right",
                    "Look at him, Tomas — forty years at the tiller and Bram still claims a cedar strake can't take November swell."),
                say("Bram", "bram_warm", "left",
                    "Cedar rides fast in fair wind, shipwright. Try bumping an Oakhaven stone piling in cross-tide and tell me how cedar likes limestone."),
                say("Pietro", "pietro_determined", "right",
                    "Only hits the piling if the helmsman forgets where the rudder sits! My hulls turn on a copper penny."),
                say("Bram", "bram_neutral", "left",
                    "Funny — last winter I hauled your copper penny off the Mire mudflat with my ugly oak tugboat."),
                say("Pietro", "pietro_neutral", "right",
                    "That was an unmarked eel-weir and you swore on two jugs of cider you'd stop telling apprentices."),
                say("Tomas", "tomas_warm", "left",
                    "Wait until the harbor opens again. You two can settle it with a fair race from Bellwater to Highbridge Bridge."),
                say("Bram", "bram_warm", "left",
                    "Deal. Loser scrubs salt barnacles off both keels come April."),
                say("Pietro", "pietro_determined", "right",
                    "Bring a stiff wire brush, old man — my sloop already has the wind.")
            ]
        },
        "pair_dario_goran": {
            "id": "pair_dario_goran",
            "steps": [
                say("Goran", "goran_neutral", "right",
                    "Good iron holds a gate together for ten winters, Dario. Dry-fitted limestone holds a seawall for three hundred."),
                say("Dario", "dario_neutral", "left",
                    "And what swings the oak door inside your three-hundred-year stone arch, mason? Forged pintles and brass bushings."),
                say("Goran", "goran_neutral", "right",
                    "Salt eats iron every tide. A quarry block only gets tougher once brine cures the pores."),
                say("Dario", "dario_determined", "left",
                    "Not if you quench the hinge in olive oil and pack the pin with tallow. My grandfather's lock-bolts at Oakhaven never rusted once."),
                say("Tomas", "tomas_warm", "left",
                    "My uncle still greased those exact bolts every Sunday morning. Never jammed in a gale."),
                say("Goran", "goran_determined", "right",
                    "Hmph. Fair enough, smith. Cut me twelve oiled iron tie-rods for the east bastion and I'll admit metal has its uses."),
                say("Dario", "dario_determined", "left",
                    "Draw the measurements on a slate and leave it by the anvil. Better yet — bring your own chalk so you can't blame my eyes.")
            ]
        },
        "pair_maren_rosa": {
            "id": "pair_maren_rosa",
            "steps": [
                say("Maren", "maren_neutral", "left",
                    "Tell me the truth, Rosa — how much olive oil do you brush across the crust before it hits the hearth stone?"),
                say("Rosa", "rosa_neutral", "right",
                    "Just enough to make the rosemary crackle, never enough to grease a sailor's fingers on the oars. Two spoons per tray."),
                say("Maren", "maren_neutral", "left",
                    "I always used salted butter back in Oakhaven, though Veren's toll killed our butter carts three weeks ago."),
                say("Rosa", "rosa_neutral", "right",
                    "Wait until the Highbridge groves press again in October. I'll send four clay jars down to your inn before the first storm."),
                say("Tomas", "tomas_warm", "left",
                    "Half the watch volunteered for extra parapet duty just because the breeze carries your baking straight up the stairs."),
                say("Maren", "maren_determined", "left",
                    "Good! A garrison that smells dinner stays awake on watch. Now fetch two buckets of cistern water, Tomas — soup doesn't stir itself."),
                say("Rosa", "rosa_determined", "right",
                    "And don't let Bram sneak a heel off the cooling rack before the bell rings.")
            ]
        },
        "pair_henrik_matteo": {
            "id": "pair_henrik_matteo",
            "steps": [
                say("Matteo", "matteo_neutral", "left",
                    "Never thought I'd see you standing on this side of the abbey wall without the padlock badge, Captain."),
                say("Captain Henrik", "henrik_neutral", "right",
                    "You tore yours off three days before I did, Corporal. Turns out the youngest scout in my company had the clearest eyes."),
                say("Matteo", "matteo_neutral", "left",
                    "My father still farms barley twelve miles above Veren. When I left the patrol, I kept wondering if he'd call me a traitor."),
                say("Captain Henrik", "henrik_stern", "right",
                    "Your father trades barley for Mire salt so his winter pork doesn't spoil. Starving these coves hurts him as much as Oakhaven."),
                say("Tomas", "tomas_neutral", "left",
                    "Once we sign an open compact with Aldric, nobody on the ridge has to choose between inland bread and coastal salt."),
                say("Matteo", "matteo_determined", "left",
                    "I hope you're right, Tomas. I'd like to ride home next spring without hiding my face under a hood."),
                say("Captain Henrik", "henrik_determined", "right",
                    "You'll ride home in daylight, Matteo. I'll sign your discharge paper myself if Aldric's clerks dare ask.")
            ]
        },
        "pair_sera_tessa": {
            "id": "pair_sera_tessa",
            "steps": [
                say("Tessa", "tessa_neutral", "right",
                    "Hold the mortar still, Sera — you're grinding sage like you're trying to crack a Veren helmet."),
                say("Sera", "sera_warm", "left",
                    "Sorry! Habit from braiding sling-cords all morning. How fine does the leaf have to get before we add beeswax?"),
                say("Tessa", "tessa_neutral", "right",
                    "Fine enough to smear smooth across a rope burn without stinging. Watch the oil sheen along the rim."),
                say("Sera", "sera_neutral", "left",
                    "Before the blockade, I only patched scraped knees on Oakhaven jetty. Never thought I'd be boiling field dressings for twenty folk."),
                say("Tessa", "tessa_determined", "right",
                    "You've got steady hands and a quick eye, Sera. Once this coast settles down, Oakhaven could use a real dispensary right by the pier."),
                say("Tomas", "tomas_warm", "left",
                    "Maren already offered the sunny storage shed beside the Lantern & Rope if you ever want it, Sera."),
                say("Sera", "sera_warm", "left",
                    "Careful — talk like that and I might actually trade my sling pouch for an apothecary apron.")
            ]
        },
        "pair_clara_elena": {
            "id": "pair_clara_elena",
            "steps": [
                say("Elena", "elena_neutral", "left",
                    "Found the original sixty-year harbor charter tucked inside the abbey vestry chest, Clara. Look at the wax seal at the bottom."),
                say("Clara", "clara_neutral", "right",
                    "Four stamps — Oakhaven, Highbridge, Mire, and Margrave Aldric's own grandfather. Not a single inland toll above two crowns a hull."),
                say("Elena", "elena_neutral", "left",
                    "My grandmother copied the tide-tables in the margins. Back then, the Citadel floodgates were meant to stop winter storm surges, never grain barges."),
                say("Clara", "clara_determined", "right",
                    "Bring this parchment to the Citadel table, Tomas. Aldric's own lords respect precedent — seeing his grandfather's signature strips away every excuse."),
                say("Tomas", "tomas_determined", "left",
                    "Nadia's father used to quote that charter during town meetings. Seeing the real ink will steady her too."),
                say("Elena", "elena_determined", "left",
                    "I wrapped it in oiled linen so sea spray won't smudge a single letter. Guard it well.")
            ]
        },
        "pair_ines_noemi": {
            "id": "pair_ines_noemi",
            "steps": [
                say("Noemi", "noemi_neutral", "left",
                    "You're telling me there's a four-foot deep channel straight behind the Mire reed bank at dead low tide?"),
                say("Ines", "ines_determined", "right",
                    "Four feet and clean shell bottom, pilot. Veren's flat-bottom patrol boats never check it because the reeds look dry from fifty yards out."),
                say("Noemi", "noemi_determined", "left",
                    "That cuts twenty minutes off every night run to Highbridge — and keeps my keel clear of the main watch lantern."),
                say("Ines", "ines_neutral", "right",
                    "Just pole past the crooked willow stump on the port side. Two feet right of it sits an old sunken salt-barge."),
                say("Tomas", "tomas_warm", "left",
                    "Between your marsh eyes and Noemi's oars, Veren's harbor cutters might as well drop anchor and go home."),
                say("Noemi", "noemi_neutral", "left",
                    "Wait till Clara sees this inked onto the strategy chart. She might actually crack a smile.")
            ]
        },
        "pair_farid_lukas": {
            "id": "pair_farid_lukas",
            "steps": [
                say("Farid", "farid_neutral", "left",
                    "Four barrels of third-press olive oil for gear grease? Lukas, my friend, you're robbing me in broad daylight!"),
                say("Lukas", "lukas_neutral", "right",
                    "Third-press dregs are bitter as brine — nobody's dipping bread in it, merchant. Let the Citadel gears seize and your spice barges sit dry till June."),
                say("Farid", "farid_neutral", "left",
                    "Hmm. Bitter dregs or not, I still haul four oak casks uphill. Throw in a tune-up for my pier hoist winch and we have a deal."),
                say("Lukas", "lukas_determined", "right",
                    "Done — and I'll shim your cracked brass ratchet so it stops waking half of Highbridge every morning."),
                say("Tomas", "tomas_warm", "left",
                    "Feels good hearing coastal trades bargain without a Veren bailiff standing over the scale."),
                say("Farid", "farid_determined", "left",
                    "Honest haggling is the heartbeat of a free harbor, Tomas. Never let a nobleman tell you otherwise.")
            ]
        },
        "pair_bram_henrik": {
            "id": "pair_bram_henrik",
            "steps": [
                say("Bram", "bram_neutral", "left",
                    "Still take your cider warm with a pinch of clove, Henrik, or did twenty years in Veren spoil your palate?"),
                say("Captain Henrik", "henrik_neutral", "right",
                    "Didn't think you remembered that winter storm in eighty-four, helmsman. You pulled two of my supply mules out of the Oakhaven ditch."),
                say("Bram", "bram_warm", "left",
                    "Poor beasts were up to their bellies in mud while your lieutenant shouted regulations at the rain. Had to step in."),
                say("Captain Henrik", "henrik_neutral", "right",
                    "We kept this road peaceful for twenty years on simple respect. Hurts watching two bad harvests tear it all loose."),
                say("Tomas", "tomas_warm", "left",
                    "We haven't torn it beyond mending, Captain. One honest signature at the Citadel puts the trade road back together."),
                say("Captain Henrik", "henrik_determined", "right",
                    "Then let's finish our mugs and make sure Aldric listens when we knock.")
            ]
        },
        "pair_pietro_dario": {
            "id": "pair_pietro_dario",
            "steps": [
                say("Pietro", "pietro_neutral", "left",
                    "Feel the balance on these bronze rudder-pintles Dario cast this morning, Tomas. Zero air pockets, clean bevel along the eye."),
                say("Dario", "dario_determined", "right",
                    "Poured them twice because the first mold cooled uneven in the sea draft. If your sloop rams an iron boom-chain, I won't have my hinge snapping."),
                say("Pietro", "pietro_determined", "left",
                    "My cedar prow won't split either. Laminated the stem-post with oak ribs yesterday afternoon."),
                say("Tomas", "tomas_warm", "left",
                    "Veren's harbor galley won't know what hit their chain."),
                say("Dario", "dario_neutral", "right",
                    "Just bring the sloop back in one piece, Pietro — bronze isn't cheap right now.")
            ]
        },
        "pair_goran_elena": {
            "id": "pair_goran_elena",
            "steps": [
                say("Goran", "goran_neutral", "left",
                    "Checked the bell-tower arch this morning, Elena. Two keystone joints loosened in last winter's frost, so I wedged fresh limestone shims."),
                say("Elena", "elena_neutral", "right",
                    "That explains why the bronze bell rang half a note cleaner at sunrise. Thank you, Goran."),
                say("Goran", "goran_neutral", "left",
                    "Fine casting on that bell. My grandfather helped haul it up the abbey scaffolding sixty years back with hemp block-and-tackle."),
                say("Elena", "elena_determined", "right",
                    "Every stone in this keep holds a coastal family's sweat. Maybe that's why Veren never understood what it meant to lock the channel."),
                say("Tomas", "tomas_warm", "left",
                    "When the Compact is signed, we'll ring four strokes across the bay for all of them.")
            ]
        },
        "pair_maren_henrik": {
            "id": "pair_maren_henrik",
            "steps": [
                say("Maren", "maren_neutral", "left",
                    "Sit down before you stiffen up, Henrik. Corner ladle of rosemary bean stew — and put your coin purse away."),
                say("Captain Henrik", "henrik_neutral", "right",
                    "My levies padlocked your harbor pier three days ago, Maren. I don't deserve a free bowl."),
                say("Maren", "maren_neutral", "left",
                    "You also paid fair silver for every loaf your boys ate and stopped a drunken sergeant from kicking my shutter. Sit and eat."),
                say("Tomas", "tomas_warm", "left",
                    "Never argue with Maren when she's holding the silver ladle, Captain. Even Bram surrenders."),
                say("Captain Henrik", "henrik_determined", "right",
                    "Fair enough. My compliments to the kitchen — best meal I've had since leaving Highbridge.")
            ]
        },
        "pair_clara_henrik": {
            "id": "pair_clara_henrik",
            "steps": [
                say("Captain Henrik", "henrik_neutral", "right",
                    "Your tide-markers on this oak table are sharper than the Admiralty maps inside Veren Keep, Clara. Who sounded the south shoals?"),
                say("Clara", "clara_neutral", "left",
                    "Six summers in an open dory with a lead line and a notebook, Captain. Your surveyors stayed aboard deep-draft sloops and guessed the shallows."),
                say("Captain Henrik", "henrik_neutral", "right",
                    "That explains how Bram's harbor skiffs slipped straight behind my left flank on Bellwater Causeway. I lost two minutes wondering how they floated there."),
                say("Clara", "clara_determined", "left",
                    "Three feet of water at half-tide — plenty for cedar planks, lethal for Veren iron-keel cutters. You fight well when you aren't defending a bad writ, Henrik."),
                say("Tomas", "tomas_warm", "left",
                    "Put your two heads over the Twin Floodgates next. Between Clara's soundings and your knowledge of Veren's watch rotation, we won't waste a single life."),
                say("Captain Henrik", "henrik_determined", "right",
                    "Agreed. Fetch a charcoal stick, Clara — I'll mark where Aldric's signalmen change shifts.")
            ]
        },
        "pair_lukas_goran": {
            "id": "pair_lukas_goran",
            "steps": [
                say("Lukas", "lukas_neutral", "left",
                    "Took a lantern under the abbey cistern culvert this morning, Goran. Whoever cut those drainage arches understood salt frost better than any modern guild."),
                say("Goran", "goran_neutral", "right",
                    "Old Mire quarry-stone, keyed dry with lead wedges along the sill. Not a speck of lime mortar to wash out when spring tide climbs."),
                say("Lukas", "lukas_determined", "left",
                    "If we copy that exact spillway pitch on Oakhaven's lower lock next spring, the harbor won't silt up for thirty years."),
                say("Goran", "goran_determined", "right",
                    "Draw the bevel angles on cedar board, engineer. My quarry crew can dress every block before the May rains."),
                say("Tomas", "tomas_warm", "left",
                    "Hear that? You two are already rebuilding the coast before we've even finished opening the Citadel."),
                say("Goran", "goran_neutral", "right",
                    "A mason who doesn't plan for spring isn't worth his chisel, Tomas.")
            ]
        },
        "pair_rosa_farid": {
            "id": "pair_rosa_farid",
            "steps": [
                say("Rosa", "rosa_neutral", "left",
                    "Be honest, Farid — you marked down Highbridge olive oil by two copper last autumn while charging Oakhaven three extra pennies a jug."),
                say("Farid", "farid_neutral", "right",
                    "Cartage across three tollgates costs oats, axle grease, and two grumpy mules, Rosa! You think those clay jars sprout wings and glide downhill?"),
                say("Rosa", "rosa_determined", "left",
                    "Wait until Noemi's skiff runs straight from Highbridge Wharf to Oakhaven Pier at two crowns a hull. No more road-tax excuses, merchant."),
                say("Farid", "farid_determined", "right",
                    "Ha! Cut my cartage in half and I'll gladly pay your press two silver more a cask — and still sell cheaper on the quay."),
                say("Tomas", "tomas_warm", "left",
                    "See? Fair tolls don't ruin merchants — they double the trade."),
                say("Farid", "farid_determined", "right",
                    "Tell that to Margrave Aldric's treasury clerks. They think wealth comes from squeezing a dry sponge.")
            ]
        },
        "pair_ines_matteo": {
            "id": "pair_ines_matteo",
            "steps": [
                say("Ines", "ines_neutral", "left",
                    "Still squinting toward the inland olive ridge every dusk, Matteo? Veren's cavalry won't risk the mud flats after sunset."),
                say("Matteo", "matteo_neutral", "right",
                    "Old sentry habit. Besides, I used to ride that exact ridge trail carrying dispatches between Highbridge and the upland pass."),
                say("Ines", "ines_neutral", "left",
                    "You know where the fresh spring runs beside the third milestone? I used to hide salt sacks under the cedar roots there."),
                say("Matteo", "matteo_neutral", "right",
                    "Wait — those were your sacks? Half our patrol thought smugglers were ghosting across the hills at midnight!"),
                say("Ines", "ines_determined", "left",
                    "Not smugglers, corporal — Mire salt-rakers trying to pay Oakhaven's bakers before winter. Glad you're holding our lantern now."),
                say("Tomas", "tomas_warm", "left",
                    "Between the two of you watching both ridge and marsh, nothing moves along this coast without Bellwater knowing first.")
            ]
        },
        "pair_tessa_elena": {
            "id": "pair_tessa_elena",
            "steps": [
                say("Elena", "elena_neutral", "left",
                    "Those lavender slips you planted along the south abbey steps already caught the noon sun, Tessa. Haven't seen blossoms there since my mother's day."),
                say("Tessa", "tessa_neutral", "right",
                    "Salt mist actually sweetens wild rosemary and thyme if limestone shields the roots from winter wind. Best herb terrace on the whole cape."),
                say("Elena", "elena_neutral", "left",
                    "Whenever fever struck Oakhaven in January, folks had to row all the way to Highbridge for willow bark. Now both towns can draw from Bellwater."),
                say("Tessa", "tessa_determined", "right",
                    "Once the Compact holds, I'm teaching six coastal apprentices how to dry and store salves right here in the cloister loft."),
                say("Tomas", "tomas_warm", "left",
                    "Bellwater Keep was supposed to be a fortress, and you turned it back into a harbor sanctuary."),
                say("Elena", "elena_determined", "left",
                    "A sanctuary worth defending is the strongest fortress on earth, Tomas.")
            ]
        },
        "pair_noemi_pietro": {
            "id": "pair_noemi_pietro",
            "steps": [
                say("Noemi", "noemi_neutral", "left",
                    "Trimmed the foresail sheet two inches aft on your new sloop this morning, Pietro. Pointed five degrees closer into the sea breeze."),
                say("Pietro", "pietro_determined", "right",
                    "Finally a pilot who reads a yardarm by feel instead of wrenching the tiller like an ox-cart! Did she ship any spray over the bow?"),
                say("Noemi", "noemi_determined", "left",
                    "Dry as a hearth-loaf all the way past the outer channel buoys. Veren's heavy cutters couldn't touch her wake even with twelve oars."),
                say("Pietro", "pietro_neutral", "right",
                    "Good. When we push into Sluice Harbor, hang tight to the lee of the stone breakwater until Dario's sappers cut the iron link."),
                say("Tomas", "tomas_warm", "left",
                    "The two of you make crossing an armed blockade sound like an afternoon regatta."),
                say("Noemi", "noemi_determined", "left",
                    "With a Pietro hull under my boots, Tomas, it nearly is.")
            ]
        }
    }
