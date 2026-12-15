#!/usr/bin/env python3
"""
Bellwater Unified Art Pipeline — 100% Hand-Painted Ink-and-Watercolor via Nano Banana 3.
Reference-Locked Character Pipeline + Chroma-Key Alpha Decontamination + Grid Alignment
+ Side-by-Side Character Identity Contact Sheets.
"""
import argparse
import io
import json
import math
import os
import subprocess
import sys
import time
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from google import genai
from google.genai import types

ROOT = Path(__file__).resolve().parents[2]
ART_DIR = ROOT / "assets" / "art"
UI_DIR = ROOT / "assets" / "ui"
SCREENSHOTS_DIR = ROOT / "screenshots"

MODEL_NAME = "models/gemini-nano-banana-3"

# ONE UNIFIED STYLE BIBLE — NEVER MIX STYLES!
STYLE_BIBLE = (
    "Hand-painted 2D storybook JRPG illustration in warm sepia ink linework and luminous "
    "watercolor wash, inspired by SaGa Frontier 2, Legend of Mana, and Pentiment. "
    "Sunlit Adriatic and Mediterranean coastal palette: sun-bleached limestone, warm terracotta, "
    "weathered cedar wood, olive green, burnished brass, and deep Aegean teal. "
    "Crisp hand-drawn organic ink outlines, gentle paper-grain watercolor shading, warm sunlight. "
    "STRICTLY NO pixel art, NO 3D CGI render, NO anime cel-shading neon, NO dark sci-fi UI, "
    "NO text or letters or watermarks."
)


def get_client():
    key = os.environ.get("NANOBANANA_KEY", "").strip()
    if not key:
        key = subprocess.check_output(
            ["op-sa", "read", "op://Personal Agents - Always Allow/GEMINI_KEYS/nanobanana_key"],
            text=True,
        ).strip()
    return genai.Client(api_key=key)


def generate_image(client, prompt: str, ref_images=None, aspect_ratio: str = "1:1", retries: int = 3) -> Image.Image:
    contents = []
    if ref_images:
        for img in ref_images:
            if isinstance(img, (str, Path)):
                contents.append(Image.open(img).convert("RGBA"))
            else:
                contents.append(img)
    contents.append(prompt)

    cfg = types.GenerateContentConfig(
        response_modalities=["IMAGE"],
        image_config=types.ImageConfig(aspect_ratio=aspect_ratio),
    )

    last_err = None
    for attempt in range(1, retries + 1):
        try:
            resp = client.models.generate_content(
                model=MODEL_NAME,
                contents=contents,
                config=cfg,
            )
            for cand in resp.candidates or []:
                for part in cand.content.parts or []:
                    if part.inline_data and part.inline_data.data:
                        return Image.open(io.BytesIO(part.inline_data.data)).convert("RGBA")
            raise RuntimeError("No image returned in response")
        except Exception as exc:
            last_err = exc
            print(f"  [retry {attempt}/{retries}] Nano Banana 3 error: {exc}", file=sys.stderr)
            time.sleep(2.5 * attempt)
    raise RuntimeError(f"Nano Banana 3 failed after {retries} retries: {last_err}")


# ---------------------------------------------------------------------------
# Clean Chroma-Key Alpha Extraction + Spill Decontamination (Zero Ugly Halos!)
# ---------------------------------------------------------------------------
def remove_chroma_bg(img: Image.Image, key_mode: str = "magenta") -> Image.Image:
    """
    Flood-fill + chroma-spill removal from image edges so interior details stay intact.
    key_mode='magenta' (#FF00FF) works best for characters/trees/water (rare in coastal palettes).
    key_mode='green'   (#00FF00) works best for terracotta/red/magenta-accented items.
    """
    arr = np.array(img.convert("RGBA"), dtype=np.float32)
    h, w, _ = arr.shape
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]

    if key_mode == "magenta":
        # Magenta dominance: high R and B, significantly lower G
        chroma = np.minimum(r, b) - g
        # Also sample border median color to catch slight hue drift
        border = np.concatenate([arr[0, :, :3], arr[-1, :, :3], arr[:, 0, :3], arr[:, -1, :3]], axis=0)
        bg_rgb = np.median(border, axis=0)
        dist = np.sqrt(np.sum((arr[:, :, :3] - bg_rgb) ** 2, axis=2))
        is_bg_cand = (chroma > 28.0) | (dist < 46.0)
    elif key_mode == "green":
        chroma = g - np.maximum(r, b)
        border = np.concatenate([arr[0, :, :3], arr[-1, :, :3], arr[:, 0, :3], arr[:, -1, :3]], axis=0)
        bg_rgb = np.median(border, axis=0)
        dist = np.sqrt(np.sum((arr[:, :, :3] - bg_rgb) ** 2, axis=2))
        is_bg_cand = (chroma > 26.0) | (dist < 46.0)
    else:
        # White/light parchment background
        border = np.concatenate([arr[0, :, :3], arr[-1, :, :3], arr[:, 0, :3], arr[:, -1, :3]], axis=0)
        bg_rgb = np.median(border, axis=0)
        dist = np.sqrt(np.sum((arr[:, :, :3] - bg_rgb) ** 2, axis=2))
        is_bg_cand = dist < 38.0

    # Connected-component BFS from all 4 borders + interior pure-key holes (e.g. between legs/arms)
    visited = np.zeros((h, w), dtype=bool)
    from collections import deque
    q = deque()
    for x in range(w):
        if is_bg_cand[0, x]:
            visited[0, x] = True; q.append((0, x))
        if is_bg_cand[h - 1, x]:
            visited[h - 1, x] = True; q.append((h - 1, x))
    for y in range(h):
        if is_bg_cand[y, 0] and not visited[y, 0]:
            visited[y, 0] = True; q.append((y, 0))
        if is_bg_cand[y, w - 1] and not visited[y, w - 1]:
            visited[y, w - 1] = True; q.append((y, w - 1))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg_cand[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    # Also knock out very pure enclosed key holes (between legs, bowstring, handle)
    if key_mode == "magenta":
        pure_holes = (r > 185) & (b > 185) & (g < 85) & ((np.minimum(r, b) - g) > 110)
        visited |= pure_holes
    elif key_mode == "green":
        pure_holes = (g > 185) & (r < 95) & (b < 95) & ((g - np.maximum(r, b)) > 105)
        visited |= pure_holes

    alpha = np.where(visited, 0.0, 255.0)

    # Anti-alias 1-2px halo fringe & suppress chroma spill near border
    # Dilate visited mask by 2px to locate edge pixels
    mask_img = Image.fromarray((visited.astype(np.uint8) * 255), mode="L")
    near_bg = np.array(mask_img.filter(ImageFilter.MaxFilter(5)), dtype=np.uint8) > 0
    edge = near_bg & (~visited)

    if key_mode == "magenta":
        # Suppress magenta cast on edge pixels
        spill = np.maximum(0.0, np.minimum(r, b) - g)
        edge_soft = edge & (spill > 12.0)
        arr[:, :, 0] = np.where(edge_soft, np.minimum(r, g + 18.0), r)
        arr[:, :, 2] = np.where(edge_soft, np.minimum(b, g + 18.0), b)
        alpha = np.where(edge & (spill > 20.0), np.clip(255.0 - (spill - 18.0) * 4.5, 0.0, 255.0), alpha)
    elif key_mode == "green":
        spill = np.maximum(0.0, g - np.maximum(r, b))
        edge_soft = edge & (spill > 12.0)
        arr[:, :, 1] = np.where(edge_soft, np.minimum(g, np.maximum(r, b) + 12.0), g)
        alpha = np.where(edge & (spill > 20.0), np.clip(255.0 - (spill - 18.0) * 4.5, 0.0, 255.0), alpha)

    arr[:, :, 3] = alpha
    out = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGBA")
    # Drop tiny stray specks (<12px isolated islands) via alpha morphological clean
    return out


def normalize_sprite_grid(
    raw_sheet: Image.Image,
    cols: int,
    rows: int,
    cell_w: int,
    cell_h: int,
    key_mode: str = "magenta",
    foot_margin: int = 8,
    fill_ratio: float = 0.84,
) -> Image.Image:
    """
    Slice a raw cols x rows sprite sheet, remove chroma background cleanly,
    crop each cell to its tight non-empty bounding box, and re-center with uniform
    foot baseline inside a clean (cols*cell_w, rows*cell_h) RGBA spritesheet.
    """
    clean = remove_chroma_bg(raw_sheet, key_mode=key_mode)
    sw, sh = clean.size
    cw, ch = sw / cols, sh / rows

    out = Image.new("RGBA", (cols * cell_w, rows * cell_h), (0, 0, 0, 0))
    # Compute reference height across cells so character stays consistent scale across poses!
    crops = []
    max_h = 1
    for r in range(rows):
        for c in range(cols):
            # Inset 2% to avoid neighbor bleed
            x0 = int(round(c * cw + cw * 0.02))
            y0 = int(round(r * ch + ch * 0.02))
            x1 = int(round((c + 1) * cw - cw * 0.02))
            y1 = int(round((r + 1) * ch - ch * 0.02))
            sub = clean.crop((x0, y0, x1, y1))
            bbox = sub.getbbox()
            if bbox:
                sub = sub.crop(bbox)
                max_h = max(max_h, sub.height)
            crops.append((r, c, sub if bbox else None))

    target_h = int((cell_h - foot_margin * 2) * fill_ratio)
    base_scale = target_h / float(max_h)

    for r, c, sub in crops:
        if sub is None:
            continue
        # Cap width to cell_w - 8 while keeping shared scale where possible
        sc = min(base_scale, (cell_w - 8) / float(max(1, sub.width)), (cell_h - foot_margin * 2) / float(max(1, sub.height)))
        nw = max(1, int(round(sub.width * sc)))
        nh = max(1, int(round(sub.height * sc)))
        resized = sub.resize((nw, nh), Image.Resampling.LANCZOS)
        dx = c * cell_w + (cell_w - nw) // 2
        dy = (r + 1) * cell_h - foot_margin - nh
        out.alpha_composite(resized, (dx, dy))

    return out


def trim_and_pad_prop(raw_img: Image.Image, target_w: int, target_h: int, key_mode: str = "magenta", bottom_align: bool = True) -> Image.Image:
    clean = remove_chroma_bg(raw_img, key_mode=key_mode)
    bbox = clean.getbbox()
    if not bbox:
        return clean.resize((target_w, target_h), Image.Resampling.LANCZOS)
    sub = clean.crop(bbox)
    sc = min((target_w - 8) / float(sub.width), (target_h - 8) / float(sub.height))
    nw = max(1, int(round(sub.width * sc)))
    nh = max(1, int(round(sub.height * sc)))
    resized = sub.resize((nw, nh), Image.Resampling.LANCZOS)
    out = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    dx = (target_w - nw) // 2
    dy = (target_h - 4 - nh) if bottom_align else (target_h - nh) // 2
    out.alpha_composite(resized, (dx, dy))
    return out


# ---------------------------------------------------------------------------
# Vertical Slice Character Definitions (Ordinary Human Names — ZERO Job Puns!)
# ---------------------------------------------------------------------------
VS_CHARACTERS = {
    "tomas": {
        "name": "Tomas",
        "kind": "hero",
        "desc": (
            "19-year-old coastal lock-keeper's apprentice. Sun-tanned warm skin, windblown chestnut-brown hair, "
            "earnest hazel eyes, lean sturdy build. Wearing a cream linen rolled-sleeve tunic, faded sea-slate "
            "canvas vest with tarnished brass buttons, a leather waist sash with a short coiled hemp rope, "
            "dark brown breeches, and scuffed harbor leather boots. Carries a brass-shod wooden boat-hook polearm."
        ),
        "expressions": [
            ("neutral", "calm, observant, steady expression, slight thoughtful gaze"),
            ("determined", "focused, resolute expression, brow furrowed with quiet courage"),
            ("warm", "gentle honest smile, warm sunlit eyes, relaxed posture"),
        ],
    },
    "nadia": {
        "name": "Nadia",
        "kind": "hero",
        "desc": (
            "20-year-old harbor magistrate's daughter. Warm olive skin, dark chestnut hair in a neat side braid "
            "pinned with a small hammered-bronze shell clasp, sharp dark eyes. Wearing a deep Adriatic-teal "
            "short pleated mantle over an ivory linen collared blouse, tailored charcoal coastal riding breeches, "
            "and laced calfskin boots. Carries a slender steel canal-sabre with a brass basket guard."
        ),
        "expressions": [
            ("neutral", "composed, dignified, thoughtful expression"),
            ("troubled", "conflicted, pained, burdened expression, downcast eyes full of care"),
            ("determined", "fierce principled resolve, lifted chin, steady gaze"),
        ],
    },
    "bram": {
        "name": "Bram",
        "kind": "hero",
        "desc": (
            "52-year-old retired tugboat helmsman with a bad knee. Broad weathered face, short salt-and-pepper "
            "beard and cropped silver-grey hair, crinkled eyes with dry wit. Wearing a sea-worn rust-brown "
            "canvas oilskin coat over a coarse striped fisherman sweater, a leather-and-brass knee brace strap "
            "over his right trouser leg, and heavy sea boots. Carries a heavy iron-headed harbor belaying maul."
        ),
        "expressions": [
            ("neutral", "weathered dry-humored half-smirk, steady seasoned gaze"),
            ("stern", "grim protective scowl, jaw set like weathered oak"),
            ("warm", "hearty wry grin, eyes crinkling warmly"),
        ],
    },
    "sera": {
        "name": "Sera",
        "kind": "hero",
        "desc": (
            "17-year-old coastal apothecary's runner. Sun-freckled warm skin, lively auburn hair tied high in "
            "a messy bun tucked with tiny sprigs of rosemary, bright amber eyes. Wearing a terracotta linen "
            "apron with stitched herb pouches over an oatmeal sleeveless tunic, leather bracers, patched olive "
            "trousers, and swift laced boots. Carries a braided leather sling and pouch of smooth river stones."
        ),
        "expressions": [
            ("neutral", "alert, quick-witted, energetic expression"),
            ("determined", "fiery, defiant scowl, ready to throw a stone"),
            ("warm", "bright mischievous grin, full of spark"),
        ],
    },
    "henrik": {
        "name": "Captain Henrik",
        "kind": "npc",
        "desc": (
            "38-year-old Veren toll-warden captain. Clipped ash-blond hair, neat trimmed stubble, tired "
            "grey eyes, straight military posture — stern and duty-bound, NOT a cartoon villain. Wearing a "
            "slate-blue Veren wool surcoat over a worn steel-and-leather brigandine, a brass lock-and-scales "
            "cloak clasp, and tall riding gauntlets. Carries a steel officer's partisan."
        ),
        "expressions": [
            ("neutral", "measured, weary, disciplined expression"),
            ("stern", "cold uncompromising command, furrowed brow"),
        ],
    },
    "maren": {
        "name": "Maren",
        "kind": "npc",
        "desc": (
            "44-year-old innkeeper of the Lantern and Rope Inn in Oakhaven. Warm round cheeks, dark hair "
            "gathered under a cream linen headscarf, kind observant brown eyes. Wearing a patterned terracotta "
            "and ochre woven shawl over a dark indigo linen dress and flour-dusted apron."
        ),
        "expressions": [
            ("neutral", "warm welcoming smile, hospitable posture"),
            ("troubled", "worried, furrowed brow, hands clasped"),
        ],
    },
}

VS_ENEMIES = {
    "veren_levy": {
        "name": "Veren Toll-Levy",
        "scale_px": 256,
        "desc": (
            "Inland Veren militiaman guard. Wearing a rounded iron kettle helm, slate-blue wool tabard over "
            "quilted gambeson, leather belt, and heavy boots, wielding a long iron-headed halberd polearm."
        ),
    },
    "veren_arbalest": {
        "name": "Veren Arbalest",
        "scale_px": 256,
        "desc": (
            "Inland Veren crossbow scout. Wearing a weathered hooded slate-blue wool cloak over leather jerkin, "
            "quiver of bolts at hip, aiming a sturdy wooden-and-steel windlass crossbow."
        ),
    },
    "harbor_mastiff": {
        "name": "Veren Watch-Hound",
        "scale_px": 256,
        "desc": (
            "Heavy muscular brindle coastal guard mastiff wearing a thick brass-studded leather collar and "
            "slate-blue canvas harness coat, crouching low in a fierce alert stance."
        ),
    },
}


def generate_character_pipeline(client, cid: str, spec: dict, force: bool = False):
    print(f"\n=== Reference-Locked Pipeline: {spec['name']} ({cid}) ===")
    ref_dir = ART_DIR / "refs"
    port_dir = ART_DIR / "portraits"
    spr_dir = ART_DIR / "sprites"
    ref_dir.mkdir(parents=True, exist_ok=True)
    port_dir.mkdir(parents=True, exist_ok=True)
    spr_dir.mkdir(parents=True, exist_ok=True)

    master_path = ref_dir / f"{cid}_master.png"
    if force or not master_path.exists():
        prompt = (
            f"{STYLE_BIBLE} Character model reference sheet of {spec['name']}: {spec['desc']} "
            "Show ONE clean full-body front-three-quarter standing illustration centered on a plain warm cream "
            "paper background, showing full head to boots, exact face, hairstyle, outfit details, colors, and "
            "weapon clearly visible. Single figure only, no text labels, no borders."
        )
        print(f"  [1/4] Generating Master Ref -> {master_path.name}")
        img = generate_image(client, prompt, aspect_ratio="3:4")
        img.save(master_path)
    master_img = Image.open(master_path).convert("RGBA")

    # 2. Dialogue Portraits (referenced directly from Master Sheet!)
    for expr_id, expr_desc in spec["expressions"]:
        p_path = port_dir / f"{cid}_{expr_id}.png"
        if force or not p_path.exists():
            prompt = (
                f"{STYLE_BIBLE} Using the EXACT SAME character from the reference image (identical face, hair, "
                f"age, skin tone, clothing, and accessories), paint a waist-up RPG dialogue portrait of {spec['name']} "
                f"facing slightly right with a {expr_desc}. "
                "Solid flat bright magenta (#FF00FF) chroma-key background with zero shadows or gradient on the background, "
                "clean crisp dark sepia ink silhouette outline around the character, no frame, no text."
            )
            print(f"  [2/4] Generating Portrait ({expr_id}) -> {p_path.name}")
            raw = generate_image(client, prompt, ref_images=[master_img], aspect_ratio="1:1")
            clean = trim_and_pad_prop(raw, 384, 384, key_mode="magenta", bottom_align=True)
            clean.save(p_path)

    # 3. Overworld Walk Sprite Sheet (4 rows: Down, Up, Left, Right x 3 cols: StepL, Idle, StepR)
    ow_path = spr_dir / f"{cid}_overworld.png"
    if force or not ow_path.exists():
        prompt = (
            f"{STYLE_BIBLE} Using the EXACT SAME character from the reference image (identical face, hairstyle, "
            f"outfit colors, and proportions), paint a clean 2D top-down 3/4 RPG overworld character sprite sheet "
            "arranged in a strict evenly-spaced 3 columns by 4 rows grid (12 small full-body storybook hand-painted figures, "
            "slightly stylized 3.5-head chibi-realistic storybook proportions like Legend of Mana / Suikoden HD): "
            "Row 1 (top): walking DOWN toward viewer (left step, standing idle, right step). "
            "Row 2: walking UP away from viewer (left step, standing idle, right step). "
            "Row 3: walking LEFT (left step, standing idle, right step). "
            "Row 4 (bottom): walking RIGHT (left step, standing idle, right step). "
            "Every figure must have the exact same height and stay cleanly inside its grid cell without touching neighbors. "
            "Solid flat pure bright magenta (#FF00FF) chroma-key background everywhere, NO grid lines, NO cast shadows on ground, NO text."
        )
        print(f"  [3/4] Generating Overworld Walk Sheet -> {ow_path.name}")
        raw = generate_image(client, prompt, ref_images=[master_img], aspect_ratio="3:4")
        raw.save(ref_dir / f"{cid}_overworld_raw.png")
        norm = normalize_sprite_grid(raw, cols=3, rows=4, cell_w=128, cell_h=128, key_mode="magenta", foot_margin=6, fill_ratio=0.86)
        norm.save(ow_path)

    # 4. Battle Multi-Frame Sprite Sheet (only for playable heroes: 3 cols x 2 rows = 6 poses)
    if spec["kind"] == "hero":
        bt_path = spr_dir / f"{cid}_battle.png"
        if force or not bt_path.exists():
            prompt = (
                f"{STYLE_BIBLE} Using the EXACT SAME character from the reference image (identical face, hairstyle, "
                f"outfit, and exact weapon), paint a clean side-view RPG battle animation sprite sheet of {spec['name']} "
                "facing LEFT (towards enemies on the left side of screen), arranged in a strict evenly-spaced "
                "3 columns by 2 rows grid (6 full-body hand-painted action poses, identical scale across all 6 cells): "
                "Top-Left: ready combat idle stance (breathing upright, weapon held ready). "
                "Top-Center: second combat idle frame (slight weight shift/breathing crouch, weapon angled slightly). "
                "Top-Right: dynamic forward attack lunge swinging/striking with their weapon. "
                "Bottom-Left: Tide-Seal casting pose (one hand raised channeling coastal wind/water light). "
                "Bottom-Center: hurt recoil pose (flinching back defensively from a hit). "
                "Bottom-Right: triumphant victory pose (holding weapon proudly, warm smile). "
                "Solid flat pure bright magenta (#FF00FF) chroma-key background everywhere, NO grid lines, NO ground shadows, NO text."
            )
            print(f"  [4/4] Generating Battle Sprite Sheet -> {bt_path.name}")
            raw = generate_image(client, prompt, ref_images=[master_img], aspect_ratio="3:2")
            raw.save(ref_dir / f"{cid}_battle_raw.png")
            norm = normalize_sprite_grid(raw, cols=3, rows=2, cell_w=224, cell_h=224, key_mode="magenta", foot_margin=10, fill_ratio=0.84)
            norm.save(bt_path)


def generate_enemy_pipeline(client, eid: str, spec: dict, force: bool = False):
    print(f"\n=== Reference-Locked Enemy Pipeline: {spec['name']} ({eid}) ===")
    ref_dir = ART_DIR / "refs"
    spr_dir = ART_DIR / "sprites"
    ref_dir.mkdir(parents=True, exist_ok=True)
    spr_dir.mkdir(parents=True, exist_ok=True)

    bt_path = spr_dir / f"enemy_{eid}_battle.png"
    if force or not bt_path.exists():
        prompt = (
            f"{STYLE_BIBLE} Paint a clean side-view 2D RPG battle animation sprite sheet of a {spec['name']}: "
            f"{spec['desc']} Facing RIGHT (toward heroes on the right side of the battlefield), arranged in a "
            "strict evenly-spaced 2 columns by 2 rows grid (4 full-body hand-painted poses at identical scale): "
            "Top-Left: ready combat idle stance. "
            "Top-Right: subtle second combat idle stance (breathing/shifted weight). "
            "Bottom-Left: fierce forward attack lunge / firing strike. "
            "Bottom-Right: hurt recoil flinching backward. "
            "Solid flat pure bright magenta (#FF00FF) chroma-key background everywhere, NO grid lines, NO ground shadows, NO text."
        )
        print(f"  Generating Enemy Battle Sheet -> {bt_path.name}")
        raw = generate_image(client, prompt, aspect_ratio="1:1")
        raw.save(ref_dir / f"enemy_{eid}_raw.png")
        sz = int(spec["scale_px"])
        norm = normalize_sprite_grid(raw, cols=2, rows=2, cell_w=sz, cell_h=sz, key_mode="magenta", foot_margin=10, fill_ratio=0.84)
        norm.save(bt_path)


def generate_ui_and_world_art(client, force: bool = False):
    print("\n=== Generating Bespoke UI Chrome, Title Vista, Painted Maps & Y-Sorted Props ===")
    UI_DIR.mkdir(parents=True, exist_ok=True)
    (ART_DIR / "maps").mkdir(parents=True, exist_ok=True)
    (ART_DIR / "props").mkdir(parents=True, exist_ok=True)
    (ART_DIR / "backdrops").mkdir(parents=True, exist_ok=True)

    # 1. Title Vista (16:9 full-bleed golden-hour Bellwater Keep)
    p = ART_DIR / "backdrops" / "title_bellwater_keep.png"
    if force or not p.exists():
        print(f"  Generating Title Vista -> {p.name}")
        img = generate_image(
            client,
            f"{STYLE_BIBLE} Sweeping wide cinematic golden-hour watercolor landscape painting of Bellwater Keep, "
            "a weathered sun-bleached limestone tidal-island abbey with terracotta roofs and a bronze harbor bell-tower "
            "rising from calm shimmering Adriatic teal waters, connected to a coastal olive-terraced harbor village "
            "by a stone causeway and canal lock-gates. Warm glowing harbor lanterns, sailboats moored below, soft sea-mist "
            "and warm amber sunset sky. Leave generous calm open golden sky in the upper-left and calm sea on the left "
            "for clean UI breathing room. ZERO text, ZERO title logo, ZERO UI boxes.",
            aspect_ratio="16:9",
        )
        img.resize((1920, 1080), Image.Resampling.LANCZOS).save(p)

    # 2. Battle Backdrop: Oakhaven Stone Causeway (16:9 perspective arena)
    p = ART_DIR / "backdrops" / "battle_oakhaven_pier.png"
    if force or not p.exists():
        print(f"  Generating Battle Backdrop -> {p.name}")
        img = generate_image(
            client,
            f"{STYLE_BIBLE} Classic 2D JRPG side-view battle arena background painted in warm ink and watercolor: "
            "a wide sun-warmed cobblestone harbor causeway and stone quay occupying the lower 55% of the frame "
            "(flat open fighting ground with weathered flagstone cracks and stone bollards at the far edge), "
            "overlooking calm shimmering Aegean teal harbor water, moored wooden fishing boats, terraced olive hills, "
            "terracotta coastal roofs, and an ancient stone canal lock-gate in the golden afternoon distance. "
            "NO characters, NO monsters, NO text, NO UI.",
            aspect_ratio="16:9",
        )
        img.resize((1920, 1080), Image.Resampling.LANCZOS).save(p)

    # 3. Oakhaven Pier Hand-Painted Overworld Ground Canvas (NO buildings baked onto walkways!)
    p = ART_DIR / "maps" / "oakhaven_pier_ground.png"
    if force or not p.exists():
        print(f"  Generating Oakhaven Pier Ground Canvas -> {p.name}")
        img = generate_image(
            client,
            f"{STYLE_BIBLE} Top-down 3/4 RPG overworld terrain painting of a sunlit Adriatic coastal harbor town "
            "(Oakhaven Pier) viewed from above at a gentle RPG camera angle. "
            "Upper third: gently sloping sun-warmed ochre cobblestone town terrace bordered by olive-green grass "
            "and low dry-stone retaining walls, with clear flat open stone courtyard spaces ready for buildings to be placed on top. "
            "Middle third: wide sun-bleached limestone promenade road and stone market square running horizontally, "
            "with warm flagstones, stone steps leading down, and a sturdy broad limestone pier jutting down into the harbor. "
            "Lower third: luminous deep Aegean teal and turquoise harbor water with painterly sunlit ripples, gentle foam "
            "along the seawall, and a sandy tidal cove on the lower-left edge. "
            "IMPORTANT: Paint ONLY the ground terrain, flagstones, seawall, stone steps, sandy shore, grass, and water! "
            "DO NOT draw any houses, roofs, characters, boats, trees, or UI labels — keep walkways and building pads completely open and clean.",
            aspect_ratio="16:9",
        )
        img.resize((2048, 1152), Image.Resampling.LANCZOS).save(p)

    # 4. Oakhaven Inn Interior (Lantern & Rope Inn — cozy warm hand-painted tavern room)
    p = ART_DIR / "maps" / "oakhaven_inn_interior.png"
    if force or not p.exists():
        print(f"  Generating Oakhaven Inn Interior -> {p.name}")
        img = generate_image(
            client,
            f"{STYLE_BIBLE} Top-down 3/4 RPG interior map painting of a cozy Mediterranean coastal harbor tavern "
            "(the Lantern and Rope Inn), surrounded by dark warm sepia-brown vignette framing at the outer edges. "
            "Thick warm lime-plaster upper wall with a crackling stone hearth fireplace on the upper-left, "
            "a polished cedar-wood bar counter with brass lantern and cider casks along the upper-right, "
            "sunlit arched harbor window in the center back wall, worn warm honey-oak plank floorboards across the wide walkable center, "
            "two rustic round wooden tables with benches tucked to the sides, a woven terracotta hearth rug, "
            "and a clear welcoming wooden exit doorway centered along the bottom wall. "
            "NO characters, NO floating text, NO UI.",
            aspect_ratio="3:2",
        )
        img.resize((1280, 800), Image.Resampling.LANCZOS).save(p)

    # 5. Separately Layered Y-Sorted Architecture & Props (for Oakhaven Pier!)
    props = [
        ("inn_building", 520, 420, "magenta",
         "Top-down 3/4 RPG hand-painted storybook coastal harbor Inn building (two-story sun-bleached limestone and warm cream plaster tavern with weathered terracotta tiled pitched roof, timber balcony, wooden porch steps, hanging wrought-iron lantern sign, shuttered windows, flower boxes). Solid flat bright magenta (#FF00FF) chroma-key background, NO ground shadow, NO text."),
        ("lock_house", 460, 400, "magenta",
         "Top-down 3/4 RPG hand-painted weathered limestone canal Lock-House and stone toll-gate tower with terracotta roof, small bronze harbor bell in an open stone belfry arch, heavy iron sluice wheel mechanism on the side, and dark timber doorway. Solid flat bright magenta (#FF00FF) chroma-key background, NO ground shadow, NO text."),
        ("harbor_cottage", 400, 340, "magenta",
         "Top-down 3/4 RPG hand-painted small coastal Mediterranean fisherman's stone cottage with terracotta tile roof, arched teal-painted wooden door, whitewashed plaster walls, and coiled nets beside the wall. Solid flat bright magenta (#FF00FF) chroma-key background, NO ground shadow, NO text."),
        ("fishing_skiff", 260, 170, "magenta",
         "Top-down 3/4 RPG hand-painted weathered wooden coastal fishing skiff boat with faded teal and ochre painted hull, furled cream canvas sail, coiled mooring rope, and wooden oars resting inside. Solid flat bright magenta (#FF00FF) chroma-key background, NO water, NO shadow, NO text."),
        ("olive_tree", 240, 260, "magenta",
         "Top-down 3/4 RPG hand-painted gnarled Mediterranean olive tree with twisted silver-brown trunk and lush dappled dusty olive-green sunlit foliage canopy. Solid flat bright magenta (#FF00FF) chroma-key background, NO ground shadow, NO text."),
        ("market_stall", 260, 220, "magenta",
         "Top-down 3/4 RPG hand-painted coastal harbor market stall with sun-faded terracotta-and-cream striped linen awning, cedar wooden counter, woven baskets of olives, lemons, dried figs, and ceramic amphorae. Solid flat bright magenta (#FF00FF) chroma-key background, NO ground shadow, NO text."),
        ("crates_barrels", 180, 150, "magenta",
         "Top-down 3/4 RPG hand-painted cluster of weathered oak salt barrels, wooden harbor shipping crates, and a coil of thick hemp rope. Solid flat bright magenta (#FF00FF) chroma-key background, NO ground shadow, NO text."),
        ("stone_lantern", 110, 160, "magenta",
         "Top-down 3/4 RPG hand-painted weathered limestone harbor bollard post topped with a warm glowing hammered-brass oil lantern. Solid flat bright magenta (#FF00FF) chroma-key background, NO ground shadow, NO text."),
    ]
    for pname, pw, ph, km, pdesc in props:
        pp = ART_DIR / "props" / f"{pname}.png"
        if force or not pp.exists():
            print(f"  Generating Y-Sorted Prop -> {pp.name}")
            ar = "4:3" if pw >= ph else "3:4"
            raw = generate_image(client, f"{STYLE_BIBLE} {pdesc}", aspect_ratio=ar)
            clean = trim_and_pad_prop(raw, pw, ph, key_mode=km, bottom_align=True)
            clean.save(pp)

    # 6. Bespoke 9-Slice Warm Parchment & Cedar-Wood UI Panels + App Icon
    ui_assets = [
        ("panel_parchment", (512, 320), "16:9",
         "Seamless flat top-down 2D RPG UI parchment panel background texture designed for 9-slice scaling: "
         "warm aged cream-ivory handmade cotton parchment center with very subtle soft deckle paper grain, "
         "framed along all 4 outer edges by a thin refined hand-inked dark sepia wood-and-burnished-brass storybook border "
         "with delicate understated brass rivets in the 4 corners. Keep the central 80% completely open, clean, uniform bright warm parchment "
         "so dark sepia serif text is effortlessly legible on top. Fill the entire image edge-to-edge, NO text, NO dark navy."),
        ("panel_wood", (512, 256), "16:9",
         "Seamless flat top-down 2D RPG UI frame texture for 9-slice scaling: rich warm weathered Mediterranean cedar-wood plank surface "
         "in deep walnut-amber tones, bordered neatly along all 4 outer edges by hand-beveled dark timber trim and thin antique brass corner brackets. "
         "Keep the central 80% calm and evenly lit for crisp cream serif text legibility. Fill the entire image edge-to-edge, NO text."),
        ("app_icon", (512, 512), "1:1",
         f"{STYLE_BIBLE} Square macOS app icon illustration of an antique burnished-bronze harbor bell suspended in a sunlit limestone arch "
         "above shimmering Aegean teal waves and warm terracotta sunset sky, framed by a clean rounded wooden medallion border. Crisp iconic silhouette, NO text."),
    ]
    for uname, (uw, uh), ar, udesc in ui_assets:
        up = UI_DIR / f"{uname}.png"
        if force or not up.exists():
            print(f"  Generating UI Texture -> {up.name}")
            raw = generate_image(client, udesc, aspect_ratio=ar)
            raw.resize((uw, uh), Image.Resampling.LANCZOS).save(up)

    # Generate soft elliptical contact shadow + emote icons + subtle parchment button textures deterministically via Pillow
    # (crisp alpha, zero artifacts, harmonizing with our painted ink-and-watercolor aesthetic!)
    build_procedural_ui_helpers()


def build_procedural_ui_helpers():
    """Crisp soft contact shadow & subtle painted button chrome harmonized with Nano Banana parchment."""
    # Soft warm-umber elliptical ground contact shadow (128x64)
    sh = Image.new("RGBA", (128, 64), (0, 0, 0, 0))
    arr = np.zeros((64, 128, 4), dtype=np.uint8)
    yy, xx = np.mgrid[0:64, 0:128]
    dx = (xx - 63.5) / 56.0
    dy = (yy - 31.5) / 24.0
    d2 = dx * dx + dy * dy
    alpha = (np.maximum(0.0, 1.0 - d2) ** 1.65) * 128.0
    arr[:, :, 0] = 36   # warm umber shadow (never harsh pure black)
    arr[:, :, 1] = 28
    arr[:, :, 2] = 24
    arr[:, :, 3] = alpha.astype(np.uint8)
    Image.fromarray(arr, mode="RGBA").save(UI_DIR / "shadow_ellipse.png")

    # Warm storybook parchment button textures (normal / hover / pressed / disabled)
    def make_btn(fname, fill_top, fill_bot, border_col, inner_col, corner_col):
        w, h = 256, 64
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        dr = ImageDraw.Draw(img)
        for y in range(4, h - 4):
            t = (y - 4) / float(h - 9)
            col = tuple(int(fill_top[i] * (1 - t) + fill_bot[i] * t) for i in range(3)) + (248,)
            dr.line([(4, y), (w - 5, y)], fill=col)
        dr.rounded_rectangle([2, 2, w - 3, h - 3], radius=8, outline=border_col, width=3)
        dr.rounded_rectangle([6, 6, w - 7, h - 7], radius=5, outline=inner_col, width=1)
        for cx, cy in ((10, 10), (w - 11, 10), (10, h - 11), (w - 11, h - 11)):
            dr.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=corner_col)
        img.save(UI_DIR / fname)

    make_btn("btn_normal.png", (244, 234, 212), (230, 215, 186), (112, 78, 48, 255), (186, 154, 108, 180), (168, 128, 66, 255))
    make_btn("btn_hover.png", (252, 245, 224), (242, 224, 182), (166, 108, 42, 255), (218, 168, 78, 230), (208, 148, 52, 255))
    make_btn("btn_pressed.png", (218, 200, 168), (202, 182, 148), (94, 62, 36, 255), (144, 114, 78, 200), (144, 106, 52, 255))
    make_btn("btn_disabled.png", (216, 208, 194), (204, 196, 182), (138, 128, 114, 220), (168, 160, 148, 160), (150, 140, 126, 200))


# ---------------------------------------------------------------------------
# Side-by-Side Character Identity Contact Sheet Renderer
# ---------------------------------------------------------------------------
def build_identity_contact_sheets():
    SCREENSHOTS_DIR.mkdir(parents=True, exist_ok=True)
    id_dir = SCREENSHOTS_DIR / "identity"
    id_dir.mkdir(parents=True, exist_ok=True)

    font_title = ImageFont.truetype(str(ROOT / "assets/fonts/Cinzel-Variable.ttf"), 24)
    font_lbl = ImageFont.truetype(str(ROOT / "assets/fonts/CrimsonText-SemiBold.ttf"), 18)

    rows_imgs = []
    for cid, spec in VS_CHARACTERS.items():
        master_p = ART_DIR / "refs" / f"{cid}_master.png"
        port_p = ART_DIR / "portraits" / f"{cid}_neutral.png"
        ow_p = ART_DIR / "sprites" / f"{cid}_overworld.png"
        bt_p = ART_DIR / "sprites" / f"{cid}_battle.png"
        if not master_p.exists():
            continue

        row_w, row_h = 1360, 310
        card = Image.new("RGB", (row_w, row_h), (242, 234, 218))
        dr = ImageDraw.Draw(card)
        dr.rectangle([0, 0, row_w - 1, row_h - 1], outline=(120, 88, 56), width=2)
        dr.text((18, 10), f"{spec['name']} ({cid}) — Reference-Locked Identity Check", fill=(48, 32, 20), font=font_title)

        def paste_fit(img_path, box_x, box_y, box_w, box_h, label, crop_rect=None):
            dr.rectangle([box_x, box_y, box_x + box_w, box_y + box_h], fill=(228, 218, 198), outline=(156, 126, 92), width=1)
            if img_path.exists():
                im = Image.open(img_path).convert("RGBA")
                if crop_rect:
                    im = im.crop(crop_rect)
                sc = min((box_w - 12) / float(max(1, im.width)), (box_h - 12) / float(max(1, im.height)))
                nw, nh = max(1, int(im.width * sc)), max(1, int(im.height * sc))
                im = im.resize((nw, nh), Image.Resampling.LANCZOS)
                bg = Image.new("RGBA", (nw, nh), (228, 218, 198, 255))
                bg.alpha_composite(im)
                card.paste(bg.convert("RGB"), (box_x + (box_w - nw) // 2, box_y + (box_h - nh) // 2))
            dr.text((box_x + 6, box_y + box_h + 4), label, fill=(72, 48, 30), font=font_lbl)

        paste_fit(master_p, 18, 48, 210, 224, "1. Master Ref")
        paste_fit(port_p, 244, 48, 210, 224, "2. Portrait (Neutral)")
        # Show all 3 portrait expressions if available
        exprs = [e[0] for e in spec["expressions"]]
        if len(exprs) > 1:
            paste_fit(ART_DIR / "portraits" / f"{cid}_{exprs[1]}.png", 470, 48, 180, 224, f"3. Expr ({exprs[1]})")
        paste_fit(ow_p, 666, 48, 230, 224, "4. Overworld 4-Dir Walk")
        if bt_p.exists():
            paste_fit(bt_p, 912, 48, 428, 224, "5. Battle 6-Pose Sheet (Idle/Lunge/Cast/Hurt/Win)")
        else:
            dr.text((930, 140), "(Non-combatant NPC)", fill=(110, 88, 66), font=font_lbl)

        card.save(id_dir / f"{cid}_identity.png")
        rows_imgs.append(card)

    if rows_imgs:
        total_h = sum(im.height + 12 for im in rows_imgs) + 24
        sheet = Image.new("RGB", (1384, total_h), (64, 48, 36))
        y = 12
        for im in rows_imgs:
            sheet.paste(im, (12, y))
            y += im.height + 12
        out_p = id_dir / "vertical_slice_identity_sheet.png"
        sheet.save(out_p)
        print(f"CONTACT_SHEET_OK: {out_p}")


def main():
    parser = argparse.ArgumentParser(description="Bellwater Unified Nano Banana 3 Art Generator")
    parser.add_argument("--only", type=str, default="all", help="all | ui_world | chars | enemies | contacts | <char_id>")
    parser.add_argument("--force", action="store_true", help="Regenerate existing images")
    args = parser.parse_args()

    if args.only == "contacts":
        build_identity_contact_sheets()
        return

    client = get_client()

    if args.only in ("all", "ui_world"):
        generate_ui_and_world_art(client, force=args.force)

    if args.only in ("all", "chars"):
        for cid, spec in VS_CHARACTERS.items():
            generate_character_pipeline(client, cid, spec, force=args.force)
    elif args.only in VS_CHARACTERS:
        generate_character_pipeline(client, args.only, VS_CHARACTERS[args.only], force=args.force)

    if args.only in ("all", "enemies"):
        for eid, spec in VS_ENEMIES.items():
            generate_enemy_pipeline(client, eid, spec, force=args.force)
    elif args.only in VS_ENEMIES:
        generate_enemy_pipeline(client, args.only, VS_ENEMIES[args.only], force=args.force)

    build_identity_contact_sheets()


if __name__ == "__main__":
    main()
