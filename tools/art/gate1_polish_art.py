#!/usr/bin/env python3
"""
Gate 1 Polish Art Fixes:
1. Regenerate Sera battle sheet (braided leather sling, ZERO sickle), Sera determined portrait,
   and Tomas determined dynamic portrait via Nano Banana 3 using Master Refs.
2. Extract clean foreground occlusion layers (bar counter front + door lintel beam) from
   oakhaven_inn_interior.png so Maren stands BEHIND the bar and Tomas walks UNDER the doorway.
3. Generate painterly watercolor VFX sprites, soft radial dust motes, soft water ripples,
   brass active-turn ground ring, and illustrated target chevron.
"""
import math
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "art"))
import generate_art as ga

ART_DIR = ROOT / "assets" / "art"
UI_DIR = ROOT / "assets" / "ui"
VFX_DIR = ART_DIR / "vfx"
VFX_DIR.mkdir(parents=True, exist_ok=True)


def extract_inn_occlusion_layers():
    """Create crisp foreground occlusion masks directly from oakhaven_inn_interior.png."""
    inn_p = ART_DIR / "maps" / "oakhaven_inn_interior.png"
    inn = Image.open(inn_p).convert("RGBA")
    w, h = inn.size  # 1280 x 800

    # 1. Bar Counter Front Occlusion (covers Maren's lower half when she stands behind the bar!)
    # Inspecting 03_oakhaven_inn_720p: curved cedar bar counter top edge runs around y=342..385,
    # x=770..1055, curving down on the left around x=770..835, y=280..375.
    bar_mask = Image.new("L", (w, h), 0)
    dr = ImageDraw.Draw(bar_mask)
    # Polygon strictly tracing the wooden bar tabletop + front vertical apron (excludes wall/back shelves!)
    bar_poly = [
        (782, 315), (818, 344), (865, 355), (1055, 356),
        (1055, 438), (855, 438), (795, 415), (772, 370)
    ]
    dr.polygon(bar_poly, fill=255)
    bar_mask = bar_mask.filter(ImageFilter.GaussianBlur(1.5))
    bar_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    bar_layer.paste(inn, (0, 0), bar_mask)
    # Crop tightly with known offset? Even cleaner: save exact crop + anchor in map JSON!
    bbox = bar_layer.getbbox()
    bar_crop = bar_layer.crop(bbox)
    bar_crop.save(ART_DIR / "props" / "inn_bar_front.png")
    print(f"INN_BAR_MASK: bbox={bbox} size={bar_crop.size}")

    # 2. Front Doorway Lintel Beam Occlusion (sits cleanly IN FRONT of player walking through door!)
    door_mask = Image.new("L", (w, h), 0)
    dr2 = ImageDraw.Draw(door_mask)
    # Horizontal top timber beam + side posts of the bottom doorway frame
    dr2.rectangle([525, 616, 755, 672], fill=255)
    door_mask = door_mask.filter(ImageFilter.GaussianBlur(1.2))
    door_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    door_layer.paste(inn, (0, 0), door_mask)
    dbbox = door_layer.getbbox()
    door_crop = door_layer.crop(dbbox)
    door_crop.save(ART_DIR / "props" / "inn_door_lintel.png")
    print(f"INN_DOOR_MASK: bbox={dbbox} size={door_crop.size}")


def build_soft_atmosphere_and_vfx():
    """Replace any solid rectangles/squares with organic hand-crafted radial glows, ripples, rings & VFX."""
    # 1. Soft radial warm mote (32x32)
    yy, xx = np.mgrid[0:32, 0:32]
    r2 = ((xx - 15.5) / 14.0) ** 2 + ((yy - 15.5) / 14.0) ** 2
    a = (np.maximum(0.0, 1.0 - r2) ** 2.2) * 235.0
    mote = np.zeros((32, 32, 4), dtype=np.uint8)
    mote[:, :, 0] = 255
    mote[:, :, 1] = 244
    mote[:, :, 2] = 204
    mote[:, :, 3] = a.astype(np.uint8)
    Image.fromarray(mote, "RGBA").save(UI_DIR / "soft_mote.png")

    # 2. Soft painterly water shimmer ellipse (128x24)
    yy, xx = np.mgrid[0:24, 0:128]
    dx = (xx - 63.5) / 58.0
    dy = (yy - 11.5) / 7.5
    d2 = dx * dx + dy * dy
    wave = 0.78 + 0.22 * np.sin(xx * 0.25)
    wa = (np.maximum(0.0, 1.0 - d2) ** 2.0) * wave * 120.0
    rip = np.zeros((24, 128, 4), dtype=np.uint8)
    rip[:, :, 0] = 246
    rip[:, :, 1] = 242
    rip[:, :, 2] = 216
    rip[:, :, 3] = np.clip(wa, 0, 255).astype(np.uint8)
    Image.fromarray(rip, "RGBA").save(UI_DIR / "water_ripple.png")

    # 3. Brass Active-Turn Ground Ring (160x80) — warm burnished-brass double ellipse!
    ring = Image.new("RGBA", (160, 80), (0, 0, 0, 0))
    dr = ImageDraw.Draw(ring)
    dr.ellipse([10, 12, 150, 68], outline=(238, 186, 84, 235), width=5)
    dr.ellipse([18, 18, 142, 62], outline=(255, 238, 178, 185), width=2)
    ring = ring.filter(ImageFilter.GaussianBlur(0.6))
    ring.save(UI_DIR / "active_ring.png")

    # 4. Illustrated Brass & Terracotta Target Chevron (64x64)
    chev = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    dc = ImageDraw.Draw(chev)
    dc.polygon([(12, 14), (52, 14), (32, 50)], fill=(196, 78, 44, 245), outline=(66, 34, 18, 255))
    dc.polygon([(20, 19), (44, 19), (32, 40)], fill=(246, 206, 114, 240))
    chev.save(UI_DIR / "target_chevron.png")


def regenerate_character_fixes(client):
    """Fix Sera's sickle -> braided leather sling + give Tomas a dynamic action determined portrait."""
    ref_dir = ART_DIR / "refs"
    port_dir = ART_DIR / "portraits"
    spr_dir = ART_DIR / "sprites"

    sera_master = Image.open(ref_dir / "sera_master.png").convert("RGBA")
    tomas_master = Image.open(ref_dir / "tomas_master.png").convert("RGBA")

    # 1. Regenerate Sera's Battle Sprite Sheet with a BRAIDED LEATHER SLING (NO SICKLE!)
    print("Regenerating Sera battle sprite sheet (braided leather sling, NO sickle)...")
    raw_sb = ga.generate_image(
        client,
        f"{ga.STYLE_BIBLE} Using the EXACT SAME character from the reference image (Sera: freckled 17-year-old "
        "girl with auburn hair in a messy rosemary bun, terracotta linen apron over oatmeal tunic, olive trousers, "
        "laced boots), paint a clean side-view RPG battle animation sprite sheet of Sera facing LEFT, arranged in "
        "a strict evenly-spaced 3 columns by 2 rows grid (6 full-body hand-painted poses at identical scale). "
        "Her ONLY weapon is a soft flexible BRAIDED BROWN LEATHER CORD SHEPHERD'S SLING holding a smooth round "
        "grey river stone in its leather cradle pouch — STRICTLY NO sickle, NO hook, NO curved blade, NO metal weapon! "
        "Top-Left: ready combat idle stance holding a round stone in one hand and the limp braided leather sling cord dangling in the other. "
        "Top-Center: second idle stance shifting weight, twirling the braided leather sling cord gently. "
        "Top-Right: dynamic forward throwing motion whipping the braided leather sling overhead to launch a smooth river stone leftwards. "
        "Bottom-Left: Tide-Seal casting pose raising one hand surrounded by warm amber healing herbs and light. "
        "Bottom-Center: hurt recoil pose flinching back defensively. "
        "Bottom-Right: joyful victory pose pumping her fist with her leather sling draped over her shoulder. "
        "Solid flat pure bright magenta (#FF00FF) chroma-key background everywhere, NO grid lines, NO ground shadows, NO text.",
        ref_images=[sera_master],
        aspect_ratio="3:2",
    )
    raw_sb.save(ref_dir / "sera_battle_raw.png")
    norm_sb = ga.normalize_sprite_grid(raw_sb, cols=3, rows=2, cell_w=224, cell_h=224, key_mode="magenta", foot_margin=10, fill_ratio=0.84)
    norm_sb.save(spr_dir / "sera_battle.png")

    # 2. Regenerate Sera's Determined Portrait holding her braided leather sling taut with a smooth river stone
    print("Regenerating Sera determined portrait (with braided leather sling + stone)...")
    raw_sd = ga.generate_image(
        client,
        f"{ga.STYLE_BIBLE} Using the EXACT SAME character from the reference image (Sera: auburn bun with rosemary, "
        "freckles, terracotta apron with herb pouches over oatmeal tunic), paint a dynamic waist-up RPG dialogue "
        "portrait of Sera with a fiery determined grin, pulling a braided brown leather shepherd's sling cord taut "
        "with a smooth grey river stone cradled in the leather pouch, ready to whirl and strike. "
        "Solid flat bright magenta (#FF00FF) chroma-key background, crisp dark sepia ink silhouette outline, NO sickle, NO text.",
        ref_images=[sera_master],
        aspect_ratio="1:1",
    )
    ga.trim_and_pad_prop(raw_sd, 384, 384, key_mode="magenta", bottom_align=True).save(port_dir / "sera_determined.png")

    # 3. Regenerate Tomas's Determined Portrait in a genuinely dynamic angled combat-ready bust!
    print("Regenerating Tomas determined portrait (dynamic angled boat-hook stance)...")
    raw_td = ga.generate_image(
        client,
        f"{ga.STYLE_BIBLE} Using the EXACT SAME character from the reference image (Tomas: 19-year-old with "
        "windblown chestnut hair, hazel eyes, cream rolled-sleeve linen tunic, faded sea-slate canvas vest with "
        "brass buttons, rope sash), paint a dynamic three-quarter waist-up RPG action portrait of Tomas leaning "
        "forward with fierce quiet resolve, furrowed brow, mouth set firmly, gripping his brass-shod wooden boat-hook "
        "diagonally across his chest ready for battle (distinct dynamic posture, NOT standing straight forward). "
        "Solid flat bright magenta (#FF00FF) chroma-key background, crisp dark sepia ink silhouette outline, NO text.",
        ref_images=[tomas_master],
        aspect_ratio="1:1",
    )
    ga.trim_and_pad_prop(raw_td, 384, 384, key_mode="magenta", bottom_align=True).save(port_dir / "tomas_determined.png")

    # 4. Generate 4 Illustrated Hand-Painted Watercolor Battle VFX Sprites!
    vfx_specs = [
        ("vfx_slash", "Dynamic sweeping hand-painted ink-and-watercolor crescent sword/polearm slash arc in warm ivory white, burnished gold sparks, and crisp sepia ink motion strokes. Solid flat pure bright magenta (#FF00FF) background, NO characters, NO text."),
        ("vfx_water", "Dynamic swirling hand-painted ink-and-watercolor coastal tidal wave splash and foaming sea-spray burst in luminous Aegean teal, turquoise, and ivory seafoam droplets. Solid flat pure bright magenta (#FF00FF) background, NO characters, NO text."),
        ("vfx_heavy", "Forceful hand-painted ink-and-watercolor shockwave impact burst with radiating warm ochre dust clouds, terracotta kinetic streaks, and ink starburst lines. Solid flat pure bright magenta (#FF00FF) background, NO characters, NO text."),
        ("vfx_heal", "Gentle ascending hand-painted ink-and-watercolor spiral of warm amber lantern light, golden pollen motes, and tiny olive-green rosemary leaves. Solid flat pure bright magenta (#FF00FF) background, NO characters, NO text."),
    ]
    for vname, vdesc in vfx_specs:
        vp = VFX_DIR / f"{vname}.png"
        print(f"Generating Illustrated Watercolor VFX -> {vp.name}")
        raw_v = ga.generate_image(client, f"{ga.STYLE_BIBLE} {vdesc}", aspect_ratio="1:1")
        ga.trim_and_pad_prop(raw_v, 256, 256, key_mode="magenta", bottom_align=False).save(vp)


def main():
    extract_inn_occlusion_layers()
    build_soft_atmosphere_and_vfx()
    client = ga.get_client()
    regenerate_character_fixes(client)
    ga.build_identity_contact_sheets()
    print("GATE1_ART_POLISH_COMPLETE")


if __name__ == "__main__":
    main()
