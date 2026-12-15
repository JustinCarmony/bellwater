#!/usr/bin/env python3
"""Generate distinct Veren enemy officer portraits so every guard & war leader matches their sprite."""
from __future__ import annotations

import io
import os
import subprocess
from collections import deque
from pathlib import Path
from PIL import Image
from google import genai
from google.genai import types

ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "assets" / "art" / "portraits"

STYLE = (
    "Hand-painted ink-and-watercolor fantasy RPG bust portrait on a PURE FLAT SOLID WHITE (#FFFFFF) "
    "background with generous white margin around all sides (head, shoulders, weapon, and chest fully "
    "inside the frame, NEVER touching or clipped by any canvas edge). Soft organic vignette fade at the "
    "bottom of the chest. Warm Mediterranean maritime RPG art style (Suikoden II / Octopath watercolor "
    "illustration, crisp sepia ink lineart, sunlit warm palette, NO border frame, NO text, NO box)."
)

PROMPTS = {
    "veren_officer_neutral.png": (
        f"{STYLE} A stern Veren harbor levy officer in his late 30s wearing a steel kettle-helm, "
        "weathered steel breastplate over faded crimson-brick sleeves, holding an upright steel halberd "
        "cleanly inside the left frame. Both shoulders and arms fade gently into white well before the "
        "left and right edges of the image."
    ),
    "veren_sergeant_neutral.png": (
        f"{STYLE} A battle-hardened Veren causeway sergeant in his late 40s with a short grey-streaked beard, "
        "a faint scar across one cheekbone, wearing a dented iron kettle-helm with a dark navy neck-cloth "
        "and riveted leather-and-iron brigandine over slate linen. Holding a heavy wooden-shafted billhook "
        "upright beside his shoulder. Completely centered with wide white margins on all four sides."
    ),
    "veren_lieutenant_stern.png": (
        f"{STYLE} A sharp-eyed Veren naval lieutenant in her 30s with dark hair tied back tightly beneath "
        "an oilskin sea-cap with a brass Veren padlock pin, wearing a navy wool harbour coat with weathered "
        "brass pauldrons and a rolled spyglass strapped across her chest. Cool, calculating expression. "
        "Completely centered with wide white margins on all four sides."
    ),
}


def flood_clear_bg(img: Image.Image) -> Image.Image:
    im = img.convert("RGBA")
    w, h = im.size
    px = im.load()
    visited = [[False] * w for _ in range(h)]
    q: deque[tuple[int, int]] = deque()

    def is_bg(r: int, g: int, b: int, a: int) -> bool:
        if a < 15:
            return True
        return r >= 236 and g >= 232 and b >= 226 and max(r, g, b) - min(r, g, b) <= 22

    for x in range(w):
        for y in (0, h - 1):
            if is_bg(*px[x, y]):
                visited[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y][x] and is_bg(*px[x, y]):
                visited[y][x] = True
                q.append((x, y))

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                if is_bg(*px[nx, ny]):
                    visited[ny][nx] = True
                    q.append((nx, ny))

    # Trim and center neatly on 512x512 with generous padding
    bbox = im.getbbox()
    if bbox:
        crop = im.crop(bbox)
        scale = min(456.0 / crop.width, 468.0 / crop.height)
        nw = max(1, int(round(crop.width * scale)))
        nh = max(1, int(round(crop.height * scale)))
        crop = crop.resize((nw, nh), Image.Resampling.LANCZOS)
        canvas = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
        canvas.paste(crop, ((512 - nw) // 2, 512 - nh - 12), crop)
        return canvas
    return im.resize((512, 512), Image.Resampling.LANCZOS)


def main() -> None:
    api_key = subprocess.check_output(
        ["op-sa", "read", "op://Personal Agents - Always Allow/GEMINI_KEYS/nanobanana_key"],
        text=True,
    ).strip()
    client = genai.Client(api_key=api_key)
    for fname, prompt in PROMPTS.items():
        print(f"Generating {fname}...")
        resp = client.models.generate_content(
            model="gemini-3-pro-image-preview",
            contents=prompt,
            config=types.GenerateContentConfig(
                response_modalities=["IMAGE"],
                image_config=types.ImageConfig(aspect_ratio="1:1"),
            ),
        )
        raw = None
        for cand in resp.candidates:
            for part in cand.content.parts:
                if getattr(part, "inline_data", None) and part.inline_data.data:
                    raw = part.inline_data.data
                    break
        if not raw:
            raise RuntimeError(f"No image returned for {fname}")
        im = Image.open(io.BytesIO(raw))
        cleaned = flood_clear_bg(im)
        out = OUT_DIR / fname
        cleaned.save(out)
        print(f"Saved {out} ({cleaned.size})")


if __name__ == "__main__":
    main()
