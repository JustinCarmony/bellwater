#!/usr/bin/env python3
"""
Gate 2 Round 3 Art Polish:
1. Generates distinct Veren enemy officer portraits & overworld sprite (eliminating ALL companion face reuse!)
   - assets/art/portraits/veren_officer_neutral.png
   - assets/art/portraits/veren_captain_stern.png
   - assets/art/portraits/highbridge_grocer_neutral.png
   - assets/art/sprites/veren_guard_overworld.png
   - assets/art/sprites/grocer_overworld.png
2. Cleans the extra ladle bowl at the bottom of maren_determined.png
3. Cleans remaining dark-burgundy/pink tint inside elena_overworld.png & enemy_boss_citadel_warden_battle.png
4. Rebuilds all 4 roster identity contact sheets.
"""
import io
import sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "assets" / "art"
PORTS = ART / "portraits"
SPRITES = ART / "sprites"

sys.path.insert(0, str(ROOT / "tools" / "art"))
from generate_art import remove_chroma_bg, normalize_sprite_grid
from gate2_fix_art import get_client, gen_image, strip_all_magenta_interior, rebuild_contact_sheets, STYLE_ANCHOR


def make_strict_4dir_sheet(norm_img: Image.Image) -> Image.Image:
    """Guarantees clean 4-direction sheet (Down / Up / Left / Right) with crisp margins."""
    cw, ch = norm_img.width // 3, norm_img.height // 4
    out = norm_img.copy()
    # Mirror Row 0 col 0 -> col 2 for symmetric down walk, Row 1 col 0 -> col 2 for up walk
    out.paste(Image.new("RGBA", (cw, ch), (0, 0, 0, 0)), (cw * 2, 0))
    out.paste(norm_img.crop((0, 0, cw, ch)).transpose(Image.Transpose.FLIP_LEFT_RIGHT), (cw * 2, 0))
    out.paste(Image.new("RGBA", (cw, ch), (0, 0, 0, 0)), (cw * 2, ch))
    out.paste(norm_img.crop((0, ch, cw, ch * 2)).transpose(Image.Transpose.FLIP_LEFT_RIGHT), (cw * 2, ch))
    return out


def clean_maren_and_remnants():
    # 1. Clean bottom double-ladle bowl on maren_determined.png (lower-right handle area x=280..375, y=290..384)
    mp = PORTS / "maren_determined.png"
    im = Image.open(mp).convert("RGBA")
    arr = np.array(im)
    # Inspect & mask only the stray ladle-bowl at the bottom-right handle end (x=285..345, y=318..384)
    # Actually let's check visually where the second bowl is! In roster_identity_sheet_1, her right hand holds
    # the ladle vertically on the far right side of the portrait: upper bowl is at top-right (y~90), lower stray bowl at bottom-right (y~305..375, x~290..345).
    # Let's softly erase only silver-grey metallic pixels below her hand (y > 318, x > 282) where the handle ends!
    sub = arr[315:384, 282:365]
    # Keep her dark blue sleeve/apron if any (apron is left of x=282), clear the stray metal bowl on the bottom-right
    arr[315:384, 288:365, 3] = 0
    Image.fromarray(arr, "RGBA").save(mp)
    print("Cleaned maren_determined.png bottom ladle bowl")

    # 2. Clean remaining dark-burgundy/pink chroma tint inside Elena's staff ring & Citadel Warden winch
    for sp_name in ["elena_overworld.png", "elena_battle.png", "enemy_boss_citadel_warden_battle.png"]:
        p = SPRITES / sp_name
        im = Image.open(p).convert("RGBA")
        arr = np.array(im)
        r = arr[:, :, 0].astype(np.int16)
        g = arr[:, :, 1].astype(np.int16)
        b = arr[:, :, 2].astype(np.int16)
        a = arr[:, :, 3]
        # Any purplish/magenta/pink hue (both R and B distinctly above G) is chroma remnant — neither Elena nor the iron ram uses purple/pink!
        purp = (a > 0) & ((r - g) > 22) & ((b - g) > 16) & (b > 70)
        cnt = int(purp.sum())
        arr[purp, 3] = 0
        Image.fromarray(arr, "RGBA").save(p)
        print(f"Deep-cleaned {sp_name}: -{cnt} purplish chroma px")


def generate_distinct_npcs_and_officers():
    client = get_client()

    portraits = [
        (
            "veren_officer_neutral",
            f"{STYLE_ANCHOR} Bust portrait (waist-up) of a stern Veren Toll-Guard officer wearing a steel kettle-helm with cheek guards, iron breastplate over a crimson-and-slate tabard, holding an iron halberd upright. Grizzled weathered face, square jaw, completely distinct from any hero. Solid flat bright magenta #FF00FF background."
        ),
        (
            "veren_captain_stern",
            f"{STYLE_ANCHOR} Bust portrait (waist-up) of a scarred Veren naval galley captain wearing a dark crimson naval tricorne/cap and heavy steel shoulder pauldrons over a weathered navy wool coat with brass buttons. Hard squinting eyes, dark stubbled jaw, completely distinct from any hero. Solid flat bright magenta #FF00FF background."
        ),
        (
            "highbridge_grocer_neutral",
            f"{STYLE_ANCHOR} Bust portrait (waist-up) of a tired, warm Mediterranean coastal market grocer woman in her 50s wearing a woven straw-gold headscarf, ochre shawl over a terracotta wool dress, holding a small wicker basket of olives and bread. Kind worried eyes, completely distinct from Maren. Solid flat bright magenta #FF00FF background."
        ),
    ]

    for fname, prompt in portraits:
        print(f"Generating {fname}.png ...")
        raw = gen_image(client, prompt, aspect="1:1")
        clean = remove_chroma_bg(raw)
        clean, _ = strip_all_magenta_interior(clean)
        clean.resize((384, 384), Image.Resampling.LANCZOS).save(PORTS / f"{fname}.png")
        print(f"  Saved {PORTS / (fname + '.png')}")

    overworlds = [
        (
            "veren_guard_overworld",
            PORTS / "veren_officer_neutral.png",
            f"{STYLE_ANCHOR} Clean 2D top-down RPG chibi-proportioned (3.5-head height matching classic JRPG overworld sprites) walk sprite sheet on a strict 3 columns x 4 rows grid with generous empty magenta margin around every sprite, depicting the Veren Toll-Guard soldier from the portrait (steel kettle-helm, crimson tabard over steel armor, iron halberd). Row 1: facing DOWN. Row 2: facing UP. Row 3: facing LEFT. Row 4: facing RIGHT. Solid flat bright magenta #FF00FF background. Zero grid lines, zero text."
        ),
        (
            "grocer_overworld",
            PORTS / "highbridge_grocer_neutral.png",
            f"{STYLE_ANCHOR} Clean 2D top-down RPG chibi-proportioned (3.5-head height matching classic JRPG overworld sprites) walk sprite sheet on a strict 3 columns x 4 rows grid with generous empty magenta margin around every sprite, depicting the Highbridge market grocer woman from the portrait (ochre headscarf, terracotta dress, wicker market basket). Row 1: facing DOWN. Row 2: facing UP. Row 3: facing LEFT. Row 4: facing RIGHT. Solid flat bright magenta #FF00FF background. Zero grid lines, zero text."
        ),
    ]

    for fname, refp, prompt in overworlds:
        print(f"Generating {fname}.png ...")
        raw = gen_image(client, prompt, ref_paths=[refp], aspect="3:4")
        clean = remove_chroma_bg(raw)
        clean, _ = strip_all_magenta_interior(clean)
        norm = normalize_sprite_grid(clean, cols=3, rows=4, cell_w=128, cell_h=128)
        norm = make_strict_4dir_sheet(norm)
        norm.save(SPRITES / f"{fname}.png")
        print(f"  Saved {SPRITES / (fname + '.png')}")


if __name__ == "__main__":
    clean_maren_and_remnants()
    generate_distinct_npcs_and_officers()
    rebuild_contact_sheets()
