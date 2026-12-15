#!/usr/bin/env python3
"""
Phase 2 Reference-Locked 18-Companion + Antagonist Art Pipeline (100% Unified Nano Banana 3).
Generates Master Ref -> Portraits -> 4-Dir Overworld -> 6-Pose Battle Sheet for every companion,
plus complete Side-by-Side Identity Contact Sheets across all 18 companions!
"""
import argparse
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "art"))
import generate_art as ga

ART_DIR = ROOT / "assets" / "art"
SCREENSHOTS_DIR = ROOT / "screenshots"

PHASE2_CHARACTERS = {
    # Upgrade Maren & Henrik (who already have Master/Portraits/Overworld) with playable Battle Sheets!
    "maren": {
        "name": "Maren",
        "kind": "hero",
        "desc": ga.VS_CHARACTERS["maren"]["desc"] + " Wields a sturdy hammered-copper hearth poker.",
        "expressions": ga.VS_CHARACTERS["maren"]["expressions"],
    },
    "henrik": {
        "name": "Captain Henrik",
        "kind": "hero",
        "desc": ga.VS_CHARACTERS["henrik"]["desc"],
        "expressions": ga.VS_CHARACTERS["henrik"]["expressions"],
    },
    # 12 Brand-New Ordinary-Named Companions (total 18 playable companions!)
    "pietro": {
        "name": "Pietro",
        "kind": "hero",
        "desc": (
            "61-year-old master coastal shipwright. Sun-creased face, white mustache and bushy brows, warm steady eyes. "
            "Wearing a sawdust-dusted linen shirt with rolled sleeves, heavy leather carpenter's apron with wooden mallet loops, "
            "weathered slate trousers, and stout boots. Carries a curved steel-and-oak shipwright's adze."
        ),
        "expressions": [
            ("neutral", "calm, proud craftsman expression"),
            ("determined", "focused resolute expression, jaw set"),
        ],
    },
    "clara": {
        "name": "Clara",
        "kind": "hero",
        "desc": (
            "29-year-old canal cartographer and strategist. Warm olive complexion, dark wavy hair pinned back with a brass quill-clip, "
            "sharp intelligent hazel eyes, small round brass spectacles perched cleanly. Wearing an ochre wool buttoned vest over ivory shirt, "
            "leather map-case slung at hip, dark riding skirt over boots. Carries a sleek wooden-and-brass coastal crossbow."
        ),
        "expressions": [
            ("neutral", "analytical, calm, thoughtful expression"),
            ("determined", "sharp tactical resolve, slight confident nod"),
        ],
    },
    "dario": {
        "name": "Dario",
        "kind": "hero",
        "desc": (
            "34-year-old coastal iron-founder and blacksmith. Broad muscular shoulders, tanned skin, short curly dark beard and tousled hair, "
            "earnest brown eyes. Wearing a scorched russet leather smith's apron over a charcoal sleeveless tunic, heavy leather gauntlets, "
            "and iron-toed boots. Carries a heavy forged iron smithing hammer."
        ),
        "expressions": [
            ("neutral", "dependable warm smile, steady eyes"),
            ("determined", "fierce protective focus"),
        ],
    },
    "ines": {
        "name": "Ines",
        "kind": "hero",
        "desc": (
            "26-year-old salt-marsh reed hunter. Lean athletic build, wind-tanned skin, dark hair in a short practical ponytail with a marsh-heron feather, "
            "keen pale-green eyes. Wearing a hooded sage-olive waxed cloak over woven linen tunic, leather armguard, reed quiver at hip, and tall marsh boots. "
            "Carries a recurved ash hunting longbow."
        ),
        "expressions": [
            ("neutral", "quiet, observant, watchful expression"),
            ("determined", "cool focused hunter's glare"),
        ],
    },
    "matteo": {
        "name": "Matteo",
        "kind": "hero",
        "desc": (
            "23-year-old former Veren canal signalman who defected rather than burn a harbor wharf. Sunburned fair skin, tousled sandy-brown hair, "
            "honest blue-grey eyes. Wearing a stripped-insignia faded slate-blue coat over a cream tunic, brass signal-lantern clipped to belt, dark breeches. "
            "Carries a steel-tipped harbor signal halberd."
        ),
        "expressions": [
            ("neutral", "earnest, slightly guarded expression"),
            ("determined", "steadfast courageous resolve"),
        ],
    },
    "rosa": {
        "name": "Rosa",
        "kind": "hero",
        "desc": (
            "38-year-old Highbridge olive-press miller and baker. Sturdy strong build, warm chestnut skin, dark hair braided into a crown wrapped with a terracotta kerchief, "
            "bright warm eyes. Wearing a flour-dusted ivory blouse, deep olive laced bodice, full ochre canvas skirt, and sturdy boots. "
            "Carries a long iron-banded ash quarterstaff."
        ),
        "expressions": [
            ("neutral", "generous, spirited, warm expression"),
            ("determined", "fierce no-nonsense stance"),
        ],
    },
    "lukas": {
        "name": "Lukas",
        "kind": "hero",
        "desc": (
            "31-year-old canal lock engineer. Lean wire-strong frame, short neat dark-brown hair, grease smudges on cheekbone, focused amber eyes. "
            "Wearing a buttoned khaki canvas work-coat with brass calipers in breast pocket, rolled leather cuffs, heavy canvas trousers. "
            "Carries a long heavy wrought-iron lock-gear ratchet spanner."
        ),
        "expressions": [
            ("neutral", "practical, curious, composed expression"),
            ("determined", "intense problem-solving resolve"),
        ],
    },
    "elena": {
        "name": "Elena",
        "kind": "hero",
        "desc": (
            "22-year-old abbey choir cantor and bell-keeper. Gentle olive skin, long dark chestnut hair framing a serene face, luminous dark eyes. "
            "Wearing a sun-bleached ivory linen abbey robe draped with a deep Aegean-teal embroidered stole and woven bronze cord belt. "
            "Carries an ornate hand-cast bronze resonance chime-staff."
        ),
        "expressions": [
            ("neutral", "serene, compassionate, steady expression"),
            ("determined", "quiet luminous resolve"),
        ],
    },
    "farid": {
        "name": "Farid",
        "kind": "hero",
        "desc": (
            "41-year-old southern-strait salt and spice merchant. Rich warm bronze skin, neatly trimmed black beard streaked with silver, "
            "shrewd laughing dark eyes. Wearing a patterned saffron-and-teal woven coastal vest over billowy cream linen shirt, crimson sash, dark boots. "
            "Carries a curved brass-hilted maritime cutlass."
        ),
        "expressions": [
            ("neutral", "charming shrewd smile, raised brow"),
            ("determined", "sharp unyielding resolve"),
        ],
    },
    "tessa": {
        "name": "Tessa",
        "kind": "hero",
        "desc": (
            "28-year-old Highbridge apothecary and midwife. Warm pale olive skin, dark wavy bob tucked behind ears, compassionate tired eyes. "
            "Wearing a muted sage-green healer's coat with stitched glass-vial pockets over cream dress, leather satchel across chest. "
            "Carries a swinging brass-and-oak herbal censer staff."
        ),
        "expressions": [
            ("neutral", "gentle, calm, caring expression"),
            ("determined", "resolute healer's conviction"),
        ],
    },
    "goran": {
        "name": "Goran",
        "kind": "hero",
        "desc": (
            "47-year-old veteran coastal stone-mason. Heavy barrel-chested build, weathered tan face, close-cropped grey beard, scarred knuckles. "
            "Wearing a limestone-dusted coarse linen tunic under a thick leather shoulder-guard vest, heavy belt, sturdy work boots. "
            "Carries a massive steel stone-breaker chisel-maul."
        ),
        "expressions": [
            ("neutral", "stoic, dependable, rock-solid expression"),
            ("determined", "unmovable grim grit"),
        ],
    },
    "noemi": {
        "name": "Noemi",
        "kind": "hero",
        "desc": (
            "19-year-old canal courier and skiff runner. Wiry swift build, sun-kissed bronze skin, cropped windswept black hair, bright bold eyes. "
            "Wearing a cropped Aegean-teal sleeveless sailor's jerkin over cream wrap shirt, red neckerchief, fingerless leather gloves, nimble ankle boots. "
            "Carries twin curved brass-handled harbor mooring daggers."
        ),
        "expressions": [
            ("neutral", "cocky bright grin, agile stance"),
            ("determined", "keen focused readiness"),
        ],
    },
    # Key Non-Playable Antagonist (Margrave Aldric of Veren)
    "aldric": {
        "name": "Margrave Aldric",
        "kind": "npc",
        "desc": (
            "58-year-old inland Margrave of Veren. Gaunt aristocrat with combed-back silver-grey hair, sharp cheekbones, tired intelligent steel-grey eyes — "
            "pragmatic statesman, NOT a cackling cartoon villain. Wearing a tailored deep slate-blue and burgundy wool mantle fastened with a heavy iron canal-lock clasp, "
            "dark velvet doublet, leather gloves."
        ),
        "expressions": [
            ("neutral", "cold, composed, statesmanlike gravity"),
            ("stern", "uncompromising austere authority"),
        ],
    },
}


def build_all_18_contact_sheets():
    """Render clean 6-per-sheet side-by-side identity audit grids for all 18 companions + Aldric."""
    id_dir = SCREENSHOTS_DIR / "identity"
    id_dir.mkdir(parents=True, exist_ok=True)
    font_title = ImageFont.truetype(str(ROOT / "assets/fonts/Cinzel-Variable.ttf"), 22)
    font_lbl = ImageFont.truetype(str(ROOT / "assets/fonts/CrimsonText-SemiBold.ttf"), 17)

    all_order = [
        "tomas", "nadia", "bram", "sera", "maren", "pietro",
        "clara", "dario", "ines", "matteo", "rosa", "lukas",
        "elena", "farid", "tessa", "goran", "noemi", "henrik", "aldric"
    ]
    all_specs = {}
    all_specs.update(ga.VS_CHARACTERS)
    all_specs.update(PHASE2_CHARACTERS)

    cards = []
    for cid in all_order:
        spec = all_specs.get(cid)
        if not spec:
            continue
        master_p = ART_DIR / "refs" / f"{cid}_master.png"
        port_p = ART_DIR / "portraits" / f"{cid}_neutral.png"
        ow_p = ART_DIR / "sprites" / f"{cid}_overworld.png"
        bt_p = ART_DIR / "sprites" / f"{cid}_battle.png"
        if not master_p.exists():
            continue

        row_w, row_h = 1360, 290
        card = Image.new("RGB", (row_w, row_h), (242, 234, 218))
        dr = ImageDraw.Draw(card)
        dr.rectangle([0, 0, row_w - 1, row_h - 1], outline=(120, 88, 56), width=2)
        dr.text((18, 8), f"{spec['name']} ({cid}) — Reference-Locked Identity Check", fill=(48, 32, 20), font=font_title)

        def paste_fit(img_path, box_x, box_y, box_w, box_h, label):
            dr.rectangle([box_x, box_y, box_x + box_w, box_y + box_h], fill=(228, 218, 198), outline=(156, 126, 92), width=1)
            if img_path.exists():
                im = Image.open(img_path).convert("RGBA")
                sc = min((box_w - 10) / float(max(1, im.width)), (box_h - 10) / float(max(1, im.height)))
                nw, nh = max(1, int(im.width * sc)), max(1, int(im.height * sc))
                im = im.resize((nw, nh), Image.Resampling.LANCZOS)
                bg = Image.new("RGBA", (nw, nh), (228, 218, 198, 255))
                bg.alpha_composite(im)
                card.paste(bg.convert("RGB"), (box_x + (box_w - nw) // 2, box_y + (box_h - nh) // 2))
            dr.text((box_x + 6, box_y + box_h + 4), label, fill=(72, 48, 30), font=font_lbl)

        paste_fit(master_p, 18, 42, 200, 212, "1. Master Ref")
        paste_fit(port_p, 234, 42, 200, 212, "2. Neutral")
        exprs = [e[0] for e in spec["expressions"]]
        if len(exprs) > 1:
            paste_fit(ART_DIR / "portraits" / f"{cid}_{exprs[1]}.png", 450, 42, 185, 212, f"3. {exprs[1]}")
        paste_fit(ow_p, 650, 42, 225, 212, "4. Overworld 4-Dir")
        if bt_p.exists():
            paste_fit(bt_p, 890, 42, 450, 212, "5. Battle 6-Pose Sheet")
        else:
            dr.text((920, 130), "(Non-combatant Antagonist)", fill=(110, 88, 66), font=font_lbl)
        cards.append(card)

    # Pack into crisp 6-row sheets so critics can read every single face & weapon clearly!
    for page_idx in range(0, len(cards), 6):
        chunk = cards[page_idx:page_idx + 6]
        total_h = sum(im.height + 12 for im in chunk) + 24
        sheet = Image.new("RGB", (1384, total_h), (64, 48, 36))
        y = 12
        for im in chunk:
            sheet.paste(im, (12, y))
            y += im.height + 12
        out_p = id_dir / f"roster_identity_sheet_{(page_idx // 6) + 1}.png"
        sheet.save(out_p)
        print(f"ROSTER_SHEET_OK: {out_p.name} ({len(chunk)} chars)")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--batch", default="all", help="all | a | b | contacts | <cid>")
    parser.add_argument("--force", action="store_true")
    args = parser.parse_args()

    if args.batch == "contacts":
        build_all_18_contact_sheets()
        return

    batch_a = ["maren", "henrik", "pietro", "clara", "dario", "ines", "matteo", "rosa"]
    batch_b = ["lukas", "elena", "farid", "tessa", "goran", "noemi", "aldric"]

    if args.batch == "a":
        targets = batch_a
    elif args.batch == "b":
        targets = batch_b
    elif args.batch in PHASE2_CHARACTERS:
        targets = [args.batch]
    else:
        targets = batch_a + batch_b

    client = ga.get_client()
    for cid in targets:
        ga.generate_character_pipeline(client, cid, PHASE2_CHARACTERS[cid], force=args.force)

    build_all_18_contact_sheets()


if __name__ == "__main__":
    main()
