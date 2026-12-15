#!/usr/bin/env python3
"""Build a valid transparent-corner Apple .icns (magic b'icns') from assets/ui/app_icon.png."""
from __future__ import annotations

import io
import struct
from collections import deque
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SRC_PNG = ROOT / "assets" / "ui" / "app_icon.png"
OUT_ICNS = ROOT / "assets" / "ui" / "app_icon.icns"

# Standard macOS PNG-based ICNS chunk types
ICNS_SIZES = [
    (b"icp4", 16),
    (b"icp5", 32),
    (b"icp6", 64),
    (b"ic07", 128),
    (b"ic08", 256),
    (b"ic09", 512),
    (b"ic10", 1024),
    (b"ic11", 32),   # 16@2x
    (b"ic12", 64),   # 32@2x
    (b"ic13", 256),  # 128@2x
    (b"ic14", 512),  # 256@2x
]


def clear_outer_cream(img: Image.Image) -> Image.Image:
    im = img.convert("RGBA")
    w, h = im.size
    px = im.load()
    visited = [[False] * w for _ in range(h)]
    q: deque[tuple[int, int]] = deque()

    def is_outer_bg(r: int, g: int, b: int, a: int) -> bool:
        if a < 15:
            return True
        return r >= 220 and g >= 210 and b >= 188 and (r - b) <= 45

    for x in range(w):
        for y in (0, h - 1):
            if is_outer_bg(*px[x, y]):
                visited[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y][x] and is_outer_bg(*px[x, y]):
                visited[y][x] = True
                q.append((x, y))

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                if is_outer_bg(*px[nx, ny]):
                    visited[ny][nx] = True
                    q.append((nx, ny))
    return im


def main() -> None:
    im = clear_outer_cream(Image.open(SRC_PNG))
    im.save(SRC_PNG)
    chunks = bytearray()
    for tag, size in ICNS_SIZES:
        resized = im.resize((size, size), Image.Resampling.LANCZOS)
        buf = io.BytesIO()
        resized.save(buf, format="PNG")
        data = buf.getvalue()
        chunks += tag + struct.pack(">I", len(data) + 8) + data
    total = b"icns" + struct.pack(">I", len(chunks) + 8) + bytes(chunks)
    OUT_ICNS.write_bytes(total)
    print(f"Built {OUT_ICNS} ({len(total):,} bytes, magic={total[:4]!r})")


if __name__ == "__main__":
    main()
