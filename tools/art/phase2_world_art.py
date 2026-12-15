#!/usr/bin/env python3
"""
Phase 2 World, Dungeon, Boss, Enemy, Duel & War-Room Art Generator (100% Unified Nano Banana 3).
"""
import argparse
import sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "art"))
import generate_art as ga

ART_DIR = ROOT / "assets" / "art"


def generate_maps_and_backdrops(client, force: bool = False):
    maps_dir = ART_DIR / "maps"
    bg_dir = ART_DIR / "backdrops"
    wr_dir = ART_DIR / "warroom"
    props_dir = ART_DIR / "props"
    for d in (maps_dir, bg_dir, wr_dir, props_dir):
        d.mkdir(parents=True, exist_ok=True)

    # 1. Five Remaining World Maps + Bellwater Keep Hall Interior
    map_specs = [
        ("sluice_road_ground", (2048, 1152), "16:9",
         "Top-down 3/4 RPG overworld terrain painting of Sluice-Gate Road along a sunlit Adriatic coastal ridge: "
         "a winding pale ochre limestone wagon road curving across terraced olive-green hillsides, flanked by dry-stone "
         "retaining walls, weathered ancient aqueduct stone arches along the north edge, a clear roadside clearing on the west, "
         "and a shimmering Aegean teal canal waterway running along the southern border with a stone arched footbridge. "
         "Paint ONLY ground terrain, stone road, grass terraces, canal water, and low walls — NO houses, NO characters, NO carts, NO trees blocking the road."),
        ("bellwater_keep_ground", (2048, 1152), "16:9",
         "Top-down 3/4 RPG overworld terrain painting of Bellwater Keep Courtyard on a sunlit tidal abbey island: "
         "a grand sun-bleached limestone cloister courtyard occupying the center, surrounded by ancient abbey stone battlements "
         "overlooking deep Aegean teal harbor waters on the south and east, with a wide stone landing pier jutting south into the bay, "
         "an arched abbey entrance terrace along the north side, and open sunlit flagstones ready for buildings, smithy, stalls, and trees to be placed on top. "
         "Paint ONLY ground terrain, courtyard flagstones, seawalls, pier, and shimmering bay water — NO characters, NO boats, NO market stalls, NO text."),
        ("bellwater_hall_interior", (1280, 800), "3:2",
         "Top-down 3/4 RPG interior map painting of the Hearth & Strategy Hall inside Bellwater Keep (a warm historic Mediterranean tidal abbey): "
         "sunlit arched limestone cloister windows along the back north wall overlooking the sea, a grand carved oak strategy table in the center-right, "
         "a roaring arched stone hearth fireplace with warm rug on the upper-left, weathered oak plank and limestone flagstone floors across a wide walkable center, "
         "tapestry banners in Aegean teal and ochre on the stone pillars, and an open arched doorway centered along the bottom wall. "
         "NO characters, NO floating text, NO UI."),
        ("salt_pans_ground", (2048, 1152), "16:9",
         "Top-down 3/4 RPG overworld dungeon terrain painting of the Salt Pans of Mire: "
         "geometric shallow flooded coastal salt-evaporation basins glowing in luminous turquoise, pale seafoam, and warm chalky salt-crust dikes, "
         "crossed by weathered narrow limestone causeways, sunken Roman-style brick sluice channels, and damp tidal pools with pale crystalline salt rims. "
         "Atmospheric golden-mist coastal light, clearly readable flat stone causeway walkways across the water. "
         "NO characters, NO monsters, NO valves, NO text."),
        ("highbridge_market_ground", (2048, 1152), "16:9",
         "Top-down 3/4 RPG overworld terrain painting of Highbridge Market, a historic Mediterranean canal-bridge town: "
         "a wide arched limestone market bridge and broad cobblestone canal-side plazas running horizontally across a deep sunlit emerald-teal river canal, "
         "stone quayside steps descending to narrow mooring ledges, warm terracotta-trimmed stone walkways and open merchant squares ready for buildings and awnings. "
         "Paint ONLY ground flagstones, arched stone bridge deck, canal water, and stone embankments — NO buildings, NO stalls, NO characters, NO text."),
        ("sluice_citadel_ground", (2048, 1152), "16:9",
         "Top-down 3/4 RPG overworld fortress terrain painting of The Sluice Citadel: "
         "imposing sun-weathered limestone fortress battlements and a massive twin-gate canal sluice causeway spanning dark churning tidal waters, "
         "wide fortified flagstone parapet walkways leading north toward a grand bronze-bound citadel gatehouse courtyard, heavy iron mooring rings and storm-lit slate clouds breaking into warm amber dusk. "
         "Paint ONLY fortress stones, walkways, sluice channels, and water — NO characters, NO soldiers, NO text."),
    ]
    for name, sz, ar, desc in map_specs:
        p = maps_dir / f"{name}.png"
        if force or not p.exists():
            print(f"  [Map] Generating {p.name}...")
            img = ga.generate_image(client, f"{ga.STYLE_BIBLE} {desc}", aspect_ratio=ar)
            img.resize(sz, Image.Resampling.LANCZOS).save(p)

    # 2. Battle & 1v1 Duel Backdrops (1920x1080)
    bg_specs = [
        ("battle_sluice_road",
         "Classic 2D JRPG side-view battle arena background: a wide sunlit limestone coastal road occupying the lower 50% of the frame "
         "(completely flat open cobble fighting ground), overlooking gnarled olive groves, dry-stone terraces, ancient aqueduct arches, and the shimmering Aegean sea in golden afternoon light. NO characters, NO monsters, NO text."),
        ("battle_salt_pans",
         "Classic 2D JRPG side-view battle arena background: a broad flat chalk-white limestone salt-pan causeway occupying the lower 50% of the frame, "
         "flanked by shimmering shallow turquoise salt-evaporation pools, weathered brick sluice arches, and sunlit coastal sea-mist on the horizon. NO characters, NO monsters, NO text."),
        ("battle_sluice_citadel",
         "Classic 2D JRPG side-view battle arena background: an imposing wide limestone fortress bridge and sluice rampart occupying the lower 50% of the frame "
         "(flat fortified stone battleground), backed by towering bronze-studded canal floodgates, Veren slate-blue banners snapping in coastal dusk wind, and churning tidewater below. NO characters, NO monsters, NO text."),
        ("duel_highbridge",
         "Dramatic 2D JRPG 1v1 duel arena background: a narrow sunlit arched limestone canal bridge seen slightly low-angle, flat weathered bridge flagstones across the lower 45%, "
         "flanked by carved stone balustrades, terracotta canal houses, slate-blue toll banners, and sparkling river water beneath a golden late-afternoon sky. NO characters, NO text."),
        ("duel_citadel_walkway",
         "Emotional climactic 2D JRPG 1v1 duel arena background: a dramatic high limestone sluice-gate walkway above foaming harbor waters at amber-and-indigo twilight dusk, "
         "wet gleaming flagstones across the lower 45%, massive bronze harbor bell-tower silhouette and lantern light glowing in the mist behind. NO characters, NO text."),
    ]
    for name, desc in bg_specs:
        p = bg_dir / f"{name}.png"
        if force or not p.exists():
            print(f"  [Backdrop] Generating {p.name}...")
            img = ga.generate_image(client, f"{ga.STYLE_BIBLE} {desc}", aspect_ratio="16:9")
            img.resize((1920, 1080), Image.Resampling.LANCZOS).save(p)

    # 3. Illustrated Tabletop War-Room Campaign Map (Warm Painted Parchment & Carved Wood Table!)
    wr_p = wr_dir / "warroom_coastal_map.png"
    if force or not wr_p.exists():
        print(f"  [WarRoom] Generating {wr_p.name}...")
        img = ga.generate_image(
            client,
            f"{ga.STYLE_BIBLE} Overhead top-down illustration of an antique Renaissance/Mediterranean hand-painted vellum campaign map "
            "spread flat across a dark carved cedar-wood war-room table, pinned at the corners with brass compass weights. "
            "The painted parchment map depicts the Brine Coast: golden-ochre sunlit olive hills and coastal roads on the upper-left, "
            "a tidal island abbey (Bellwater Keep) in the lower-left bay connected by a stone causeway, three small inked coastal harbor villages, "
            "shallow salt-marshes in the center, and an imposing stone canal sluice fortress on the upper-right, surrounded by painted Aegean teal sea with faint compass rose rhumb lines. "
            "Keep the map spacious, warm, legible, and uncluttered so wooden troop tokens can be placed on top. STRICTLY NO text labels, NO words, NO numbers, NO pieces.",
            aspect_ratio="16:9",
        )
        img.resize((1920, 1080), Image.Resampling.LANCZOS).save(wr_p)

    # 4. New Y-Sorted Props (Bellwater Keep Tiers 1-3, Salt Pans Valves, Highbridge, Road)
    prop_specs = [
        ("abbey_facade", 560, 440,
         "Top-down 3/4 RPG hand-painted grand sun-bleached limestone coastal Abbey Keep facade with terracotta roofs, arched timber cloister doors, rose window, and tall bronze bell-tower. Solid flat bright magenta (#FF00FF) chroma-key background, NO shadow, NO text."),
        ("keep_smithy", 340, 290,
         "Top-down 3/4 RPG hand-painted open-sided coastal stone blacksmith workshop with terracotta tile roof, glowing amber brick forge furnace, iron anvil, quenching barrel, and hanging tongs. Solid flat bright magenta (#FF00FF) chroma-key background, NO shadow, NO text."),
        ("keep_bakery_table", 240, 180,
         "Top-down 3/4 RPG hand-painted rustic oak courtyard feast table draped with woven terracotta linen, piled with warm golden crusty bread loaves, olives, cheese wheels, and ceramic cider pitchers. Solid flat bright magenta (#FF00FF) chroma-key background, NO shadow, NO text."),
        ("keep_banner_stand", 140, 220,
         "Top-down 3/4 RPG hand-painted carved wooden banner pole flying a weathered Aegean teal and warm ochre pennant bearing a simple bronze harbor bell emblem. Solid flat bright magenta (#FF00FF) chroma-key background, NO shadow, NO text."),
        ("veren_banner_stand", 140, 220,
         "Top-down 3/4 RPG hand-painted iron-shod military standard flying a stern slate-blue and dark iron banner bearing a brass padlock emblem. Solid flat bright magenta (#FF00FF) chroma-key background, NO shadow, NO text."),
        ("sluice_valve_wheel", 160, 160,
         "Top-down 3/4 RPG hand-painted heavy weathered iron and brass canal sluice-gate turning wheel mounted on a damp limestone masonry pedestal. Solid flat bright magenta (#FF00FF) chroma-key background, NO shadow, NO text."),
        ("lumber_cart", 240, 180,
         "Top-down 3/4 RPG hand-painted wooden coastal merchant wagon loaded with bound cedar timber planks and coiled hemp rope. Solid flat bright magenta (#FF00FF) chroma-key background, NO shadow, NO text."),
        ("herb_garden_bed", 260, 190,
         "Top-down 3/4 RPG hand-painted low limestone-bordered coastal apothecary herb garden overflowing with rosemary, lavender, sage, and terracotta flowerpots. Solid flat bright magenta (#FF00FF) chroma-key background, NO shadow, NO text."),
        ("keep_sloop", 340, 210,
         "Top-down 3/4 RPG hand-painted sleek restored wooden Adriatic coastal sailing sloop with cream furled sail, brass fittings, and Aegean teal hull trim. Solid flat bright magenta (#FF00FF) chroma-key background, NO water, NO shadow, NO text."),
        ("citadel_gate", 520, 400,
         "Top-down 3/4 RPG hand-painted imposing limestone fortress sluice gatehouse with massive iron-bound timber floodgate doors, brass gear-wheels, and battlements. Solid flat bright magenta (#FF00FF) chroma-key background, NO shadow, NO text."),
    ]
    for pname, pw, ph, pdesc in prop_specs:
        pp = props_dir / f"{pname}.png"
        if force or not pp.exists():
            print(f"  [Prop] Generating {pp.name}...")
            ar = "4:3" if pw >= ph else "3:4"
            raw = ga.generate_image(client, f"{ga.STYLE_BIBLE} {pdesc}", aspect_ratio=ar)
            ga.trim_and_pad_prop(raw, pw, ph, key_mode="magenta", bottom_align=True).save(pp)


def generate_phase2_enemies_and_bosses(client, force: bool = False):
    enemies = {
        "salt_crab": {
            "name": "Brine-Crust Snapper",
            "scale_px": 256,
            "desc": "Armored coastal salt-marsh crab the size of a hound, with chalky salt-encrusted terracotta shell, turquoise barnacles, and heavy snapping claws.",
        },
        "marsh_heron": {
            "name": "Mire Spear-Heron",
            "scale_px": 256,
            "desc": "Tall aggressive coastal marsh heron with slate-teal plumage, ochre crest feathers, and a sharp spear-like ivory beak poised to strike.",
        },
        "veren_lancer": {
            "name": "Veren Canal Lancer",
            "scale_px": 256,
            "desc": "Heavy Veren infantryman in steel breastplate, open sallet helm, and slate-blue surcoat wielding a long steel canal pike and kite shield.",
        },
        "veren_alchemist": {
            "name": "Veren Lamp-Sapper",
            "scale_px": 256,
            "desc": "Veren siege engineer in oiled leather coat, brass goggles pushed onto hood, holding a glowing amber pitch-oil flask ready to hurl.",
        },
        "citadel_knight": {
            "name": "Margrave's Lock-Guard",
            "scale_px": 288,
            "desc": "Elite Veren heavy knight in burnished steel half-plate, dark slate-blue cloak with brass lock-sigil clasp, wielding a great two-handed poleaxe.",
        },
        "boss_brine_matriarch": {
            "name": "The Brine-Shell Matriarch",
            "scale_px": 448,
            "desc": "TOWERING colossal ancient coastal guardian crustacean leviathan (3x human height!), massive weathered limestone-and-terracotta carapace crowned with sunken bronze sluice chains, glowing Aegean teal tide-algae crevices, and colossal hammer claws.",
        },
        "boss_citadel_warden": {
            "name": "The Iron Sluice-Ram",
            "scale_px": 448,
            "desc": "TOWERING armored Veren siege-engine war-carriage (3x human height!) clad in riveted dark iron plates and slate-blue banners, brass steam-gear winch, massive bronze ram-head prow, and armored shield-bearers flanking its frame.",
        },
    }
    for eid, spec in enemies.items():
        ga.generate_enemy_pipeline(client, eid, spec, force=force)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--only", default="all", help="all | maps | enemies")
    parser.add_argument("--force", action="store_true")
    args = parser.parse_args()
    client = ga.get_client()
    if args.only in ("all", "maps"):
        generate_maps_and_backdrops(client, force=args.force)
    if args.only in ("all", "enemies"):
        generate_phase2_enemies_and_bosses(client, force=args.force)
    print("PHASE2_WORLD_ART_COMPLETE")


if __name__ == "__main__":
    main()
