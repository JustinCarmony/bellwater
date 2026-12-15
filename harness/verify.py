#!/usr/bin/env python3
"""
Bellwater Verification Harness (harness/verify.py)
Enforces all Anti-Slop Rules, Godot 4 GDScript hygiene, dialogue craft gates,
asset integrity, headless tests, memory orphan checks, and 24h release clock.
"""
import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SRC_DIR = ROOT / "src"
DATA_DIR = ROOT / "data"
ASSETS_DIR = ROOT / "assets"

BANNED_NOUNS = [
    r"\bPotch\b",
    r"\b108\s+Stars\b",
    r"\bTrue\s+Rune\b",
    r"\bUnite\s+Attack\b",
    r"\bDeseret\s+Digital\b",
]

BANNED_PUN_NAMES = [
    r"\bOrlov\s+Steam\b",
    r"\bGideon\s+Ledger\b",
    r"\bJulian\s+Quill\b",
]


def check_gdscript_hygiene():
    errors = []
    gd_files = sorted(SRC_DIR.rglob("*.gd"))
    if not gd_files:
        return ["No .gd files found under src/"]
    res_pat = re.compile(r'["\'](res://[^"\']+)["\']')
    for p in gd_files:
        rel = p.relative_to(ROOT)
        text = p.read_text(encoding="utf-8")
        for lineno, line in enumerate(text.splitlines(), 1):
            # Non-BMP characters & variation selector U+FE0F
            for ch in line:
                if ord(ch) > 0xFFFF or ord(ch) == 0xFE0F:
                    errors.append(f"{rel}:{lineno}: banned non-BMP or U+FE0F char U+{ord(ch):04X}")
                    break
            if "JSON.parse_string(" in line:
                errors.append(f"{rel}:{lineno}: banned JSON.parse_string(); use JSON.new().parse()")
            if "print_debug(" in line:
                errors.append(f"{rel}:{lineno}: banned print_debug()")
            if "TODO" in line and not line.strip().startswith("#"):
                errors.append(f"{rel}:{lineno}: unaddressed TODO in code")
            for m in res_pat.finditer(line):
                res_path = m.group(1)
                if "%" in res_path or "{" in res_path or res_path.endswith("/"):
                    continue
                disk_path = ROOT / res_path.replace("res://", "")
                if not disk_path.exists():
                    errors.append(f"{rel}:{lineno}: broken res:// path -> {res_path}")
    return errors


def check_json_and_dialogue_craft():
    errors = []
    json_files = sorted(DATA_DIR.rglob("*.json"))
    if not json_files:
        return ["No .json files found under data/"]
    total_dialogue_words = 0
    for p in json_files:
        rel = p.relative_to(ROOT)
        raw = p.read_text(encoding="utf-8")
        for ch in raw:
            if ord(ch) > 0xFFFF or ord(ch) == 0xFE0F:
                errors.append(f"{rel}: banned non-BMP or U+FE0F char U+{ord(ch):04X}")
                break
        try:
            obj = json.loads(raw)
        except json.JSONDecodeError as exc:
            errors.append(f"{rel}: invalid JSON: {exc}")
            continue
        # Ban borrowed Suikoden nouns & job-pun names everywhere in data
        for pat in BANNED_NOUNS + BANNED_PUN_NAMES:
            if re.search(pat, raw, re.IGNORECASE):
                errors.append(f"{rel}: banned term matching /{pat}/")

        # Dialogue-specific craft rules
        if "dialogue" in p.parts:
            scenes = obj.get("scenes", obj) if isinstance(obj, dict) else {}
            if isinstance(scenes, dict):
                for sid, sc in scenes.items():
                    steps = sc.get("steps", []) if isinstance(sc, dict) else []
                    for i, step in enumerate(steps):
                        if not isinstance(step, dict):
                            continue
                        if step.get("type") == "say":
                            txt = str(step.get("text", ""))
                            port = str(step.get("portrait", ""))
                            if port and not (ASSETS_DIR / "art" / "portraits" / f"{port}.png").exists():
                                errors.append(f"{rel} [{sid}#{i}]: missing portrait assets/art/portraits/{port}.png")
                            if "[i]" in txt or "[/i]" in txt:
                                errors.append(f"{rel} [{sid}#{i}]: banned [i] stage direction in dialogue")
                            wc = len(txt.split())
                            total_dialogue_words += wc
                            if wc > 34:
                                errors.append(f"{rel} [{sid}#{i}]: dialogue box too long ({wc} words > 34): {txt[:60]}...")
                        if step.get("type") == "choice":
                            for opt in step.get("options", []):
                                txt = str(opt.get("label", ""))
                                if "[i]" in txt:
                                    errors.append(f"{rel} [{sid}#{i}]: banned [i] in choice label")
    # Verify Pair Art cut-in _determined.png portraits exist for every partner!
    seals_p = DATA_DIR / "seals.json"
    if seals_p.exists():
        sd = json.loads(seals_p.read_text(encoding="utf-8"))
        for pid, pa in sd.get("pair_arts", {}).items():
            for partner in pa.get("partners", []):
                pp = ASSETS_DIR / "art" / "portraits" / f"{partner}_determined.png"
                if not pp.exists():
                    errors.append(f"Pair Art '{pid}' requires missing {pp.relative_to(ROOT)}")
    return errors, total_dialogue_words


def _point_in_poly(x, y, poly):
    inside = False
    n = len(poly)
    j = n - 1
    for i in range(n):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if ((yi > y) != (yj > y)) and (x < (xj - xi) * (y - yi) / ((yj - yi) or 1e-9) + xi):
            inside = not inside
        j = i
    return inside


def _is_walkable_pt(x, y, wb, polys, cols):
    if not (wb[0] <= x <= wb[2] and wb[1] <= y <= wb[3]):
        return False
    if polys and not any(_point_in_poly(x, y, poly) for poly in polys):
        return False
    # Exact 36x20 player footprint matching OverworldScene.gd:501 (Rect2(pt - Vector2(18, 12), Vector2(36, 20)))
    px0, py0, px1, py1 = x - 18.0, y - 12.0, x + 18.0, y + 8.0
    for r in cols:
        rx0, ry0, rx1, ry1 = r[0], r[1], r[0] + r[2], r[1] + r[3]
        if px0 < rx1 and px1 > rx0 and py0 < ry1 and py1 > ry0:
            return False
    return True


def check_map_geometry_and_sprites():
    from collections import deque
    errors = []
    # 1. Verify EVERY map spawn (with 36x20 footprint + 120Hz offsets) AND full grid BFS connectivity to every exit & NPC!
    for mp in sorted((DATA_DIR / "maps").glob("*.json")):
        md = json.loads(mp.read_text(encoding="utf-8"))
        wb = md.get("walk_bounds", [0, 0, 2048, 1152])
        polys = md.get("walk_polygons", [])
        cols = [c.get("rect", [0, 0, 0, 0]) for c in md.get("colliders", [])]
        for sname, sp in md.get("spawns", {}).items():
            sx, sy = float(sp[0]), float(sp[1])
            for dx, dy in [(0, 0), (4, 0), (-4, 0), (0, 4), (0, -4)]:
                if not _is_walkable_pt(sx + dx, sy + dy, wb, polys, cols):
                    errors.append(f"{mp.name}: spawn '{sname}' ({sx+dx},{sy+dy}) blocked by walkmesh or 36x20 collider!")
                    break
        # Grid BFS reachability (16px grid) from EVERY spawn point to all exits and NPCs!
        step = 16
        for sname, sp_pt in md.get("spawns", {}).items():
            sx0, sy0 = int(round(sp_pt[0] / step)) * step, int(round(sp_pt[1] / step)) * step
            if not _is_walkable_pt(sx0, sy0, wb, polys, cols):
                sx0, sy0 = int(sp_pt[0]), int(sp_pt[1])
            q = deque([(sx0, sy0)])
            seen = {(sx0, sy0)}
            while q:
                cx, cy = q.popleft()
                for dx, dy in [(step, 0), (-step, 0), (0, step), (0, -step)]:
                    nx, ny = cx + dx, cy + dy
                    if (nx, ny) not in seen and _is_walkable_pt(nx, ny, wb, polys, cols):
                        seen.add((nx, ny))
                        q.append((nx, ny))
            for ex in md.get("exits", []):
                ex_p = ex.get("pos", [0, 0])
                rad = float(ex.get("radius", 68.0)) + 16.0
                if not any((x - ex_p[0]) ** 2 + (y - ex_p[1]) ** 2 <= rad * rad for x, y in seen):
                    errors.append(f"{mp.name}: exit '{ex.get('id')}' at {ex_p} unreachable from spawn '{sname}'!")
            for npc in md.get("npcs", []):
                np_p = npc.get("pos", [0, 0])
                rad = 105.0 + 16.0
                if not any((x - np_p[0]) ** 2 + (y - np_p[1]) ** 2 <= rad * rad for x, y in seen):
                    errors.append(f"{mp.name}: NPC '{npc.get('id')}' at {np_p} unreachable from spawn '{sname}'!")

    # 2. Verify ZERO trapped raw #FF00FF chroma-key blobs across all sprites & portraits!
    try:
        import numpy as np
        from PIL import Image
        for folder in [ASSETS_DIR / "art" / "sprites", ASSETS_DIR / "art" / "portraits"]:
            for img_p in sorted(folder.glob("*.png")):
                arr = np.array(Image.open(img_p).convert("RGBA"))
                r = arr[:, :, 0].astype(np.int16)
                g = arr[:, :, 1].astype(np.int16)
                b = arr[:, :, 2].astype(np.int16)
                a = arr[:, :, 3]
                mag = (a > 0) & (r > 180) & (b > 175) & (g < 105) & ((r - g) > 85) & ((b - g) > 80)
                cnt = int(mag.sum())
                if cnt > 5:
                    errors.append(f"{img_p.relative_to(ROOT)}: {cnt} trapped #FF00FF magenta chroma pixels")

        # 3. Pixel-exact opaque alpha-mask Battle 6-Hero collision audit across ALL 7 splits (6F/0B..0F/6B)
        #    at BOTH 1280x720 and 1280x800, across BOTH idle frames (0 and 1)!
        test_heroes = ["tomas", "bram", "sera", "pietro", "clara", "dario"]
        hero_masks = {}
        hero_scale = 0.74
        for hid in test_heroes:
            im = Image.open(ASSETS_DIR / "art" / "sprites" / f"{hid}_battle.png").convert("RGBA")
            fw, fh = im.width // 3, im.height // 2
            hero_masks[hid] = []
            for f in (0, 1):
                sub = im.crop((f * fw, 0, (f + 1) * fw, fh))
                sw, sh = int(round(fw * hero_scale)), int(round(fh * hero_scale))
                rs = sub.resize((sw, sh), Image.Resampling.BILINEAR)
                hero_masks[hid].append(np.array(rs)[:, :, 3] > 127)

        for vw, vh in [(1280, 720), (1280, 800)]:
            quay_top = vh * 0.535
            quay_bot = vh - 196.0
            for f_cnt in range(7):
                b_cnt = 6 - f_cnt
                if f_cnt >= 5:
                    f_slots = [(0.45, 0.02), (0.58, 0.02), (0.71, 0.02), (0.49, 0.98), (0.62, 0.98), (0.75, 0.98)]
                    b_slots = [(0.86, 0.48)]
                elif b_cnt >= 4:
                    f_slots = [(0.45, 0.02), (0.49, 0.98)]
                    b_slots = [(0.60, 0.02), (0.73, 0.02), (0.86, 0.02), (0.63, 0.98), (0.75, 0.98), (0.87, 0.98)]
                else:
                    f_slots = [(0.47, 0.02), (0.61, 0.02), (0.52, 0.98), (0.66, 0.98)]
                    b_slots = [(0.76, 0.02), (0.83, 0.98), (0.87, 0.02)]
                positions = []
                for idx in range(f_cnt):
                    u, v = f_slots[idx]
                    positions.append((test_heroes[idx], vw * u, quay_top + (quay_bot - quay_top) * v))
                for idx in range(b_cnt):
                    u, v = b_slots[idx]
                    positions.append((test_heroes[f_cnt + idx], vw * u, quay_top + (quay_bot - quay_top) * v))
                for frame_idx in (0, 1):
                    canvas = np.zeros((vh, vw), dtype=np.int16)
                    for hid, px, py in positions:
                        m = hero_masks[hid][frame_idx]
                        mh, mw = m.shape
                        # Sprite2D centered=true, offset=(0,-101), scale=0.74 -> center at (px, py - 101*0.74)
                        x0 = int(round(px - mw * 0.5))
                        y0 = int(round(py - 101.0 * hero_scale - mh * 0.5))
                        cx0, cy0 = max(0, x0), max(0, y0)
                        cx1, cy1 = min(vw, x0 + mw), min(vh, y0 + mh)
                        if cx1 > cx0 and cy1 > cy0:
                            canvas[cy0:cy1, cx0:cx1] += m[cy0 - y0:cy1 - y0, cx0 - x0:cx1 - x0].astype(np.int16)
                    overlap_px = int((canvas > 1).sum())
                    if overlap_px > 0:
                        errors.append(f"Battle formation {f_cnt}F/{b_cnt}B @ {vw}x{vh} f{frame_idx}: {overlap_px} overlapping opaque hero pixels!")
    except Exception as exc:
        errors.append(f"Sprite chroma / battle formation check failed: {exc}")
    return errors


def check_fonts_and_audio():
    errors = []
    fonts = list((ASSETS_DIR / "fonts").glob("*.ttf"))
    if len(fonts) < 2:
        errors.append("Need at least 2 custom .ttf fonts in assets/fonts/")
    music = list((ASSETS_DIR / "audio" / "music").glob("*.ogg"))
    if len(music) < 3:
        errors.append(f"Need at least 3 SoundFont .ogg music tracks, found {len(music)}")
    for ogg in music:
        if ogg.stat().st_size < 50_000:
            errors.append(f"Music track too small/empty: {ogg.name}")
    sfx = list((ASSETS_DIR / "audio" / "sfx").glob("*.ogg"))
    if len(sfx) < 6:
        errors.append(f"Need at least 6 Foley .ogg SFX, found {len(sfx)}")
    return errors


def run_godot_suite():
    runner = ROOT / "tests" / "TestRunner.tscn"
    if not runner.exists():
        return []
    proc = subprocess.run(
        ["godot", "--headless", "--path", str(ROOT), "res://tests/TestRunner.tscn"],
        capture_output=True, text=True, timeout=120
    )
    out = (proc.stdout or "") + "\n" + (proc.stderr or "")
    errs = []
    if proc.returncode != 0:
        errs.append(f"Godot TestRunner exited {proc.returncode}:\n{out[-1500:]}")
    for line in out.splitlines():
        if "SCRIPT ERROR:" in line or "Parse Error:" in line or "ORPHAN_LEAK" in line:
            errs.append(f"Godot runtime error: {line}")
    return errs


def check_macos_release_bundle():
    import struct
    import tempfile
    import zipfile

    errs = []
    zip_path = ROOT / "export_builds" / "Bellwater-macOS.zip"
    if not zip_path.exists():
        return [f"Missing macOS release bundle: {zip_path.relative_to(ROOT)}"]

    with tempfile.TemporaryDirectory(prefix="bellwater_pck_verify_") as tmp:
        tmp_dir = Path(tmp)
        with zipfile.ZipFile(zip_path, "r") as zf:
            names = zf.namelist()
            exe_name = "Bellwater.app/Contents/MacOS/Bellwater"
            plist_name = "Bellwater.app/Contents/Info.plist"
            icns_name = "Bellwater.app/Contents/Resources/icon.icns"
            pck_name = "Bellwater.app/Contents/Resources/Bellwater.pck"
            for req in [exe_name, plist_name, icns_name, pck_name]:
                if req not in names:
                    errs.append(f"ZIP missing required bundle entry: {req}")
            if errs:
                return errs

            # 1. Verify Universal Mach-O FAT binary (arm64 + x86_64)
            exe_hdr = zf.read(exe_name)[:128]
            magic = struct.unpack(">I", exe_hdr[:4])[0]
            if magic != 0xCAFEBABE:
                errs.append(f"Executable is not Universal Mach-O FAT (magic=0x{magic:08X})")
            else:
                nfat = struct.unpack(">I", exe_hdr[4:8])[0]
                cputypes = set()
                for i in range(nfat):
                    cputype = struct.unpack(">I", exe_hdr[8 + i * 20:12 + i * 20])[0]
                    cputypes.add(cputype)
                # CPU_TYPE_X86_64 = 0x01000007, CPU_TYPE_ARM64 = 0x0100000C
                if 0x01000007 not in cputypes or 0x0100000C not in cputypes:
                    errs.append(f"Universal Mach-O missing arm64/x86_64 slices (found {[hex(c) for c in cputypes]})")

            # 2. Verify valid Apple .icns magic
            icns_hdr = zf.read(icns_name)[:8]
            if icns_hdr[:4] != b"icns":
                errs.append(f"Invalid icon.icns header: {icns_hdr[:4]!r}")

            # 3. Verify lean .pck (ZERO dev/test/harness/refs/tools bloat!)
            pck_bytes = zf.read(pck_name)
            forbidden_markers = [
                b"harness/", b"tools/", b"tests/", b"src/tools/",
                b"screenshots/", b"assets/art/refs/", b"LiveSceneDumper"
            ]
            for marker in forbidden_markers:
                if marker in pck_bytes:
                    errs.append(f"Exported Bellwater.pck contains dev/test bloat marker: {marker.decode()}")

            # 4. Isolated .pck cold-boot test from an EMPTY temp directory!
            pck_file = tmp_dir / "Bellwater.pck"
            pck_file.write_bytes(pck_bytes)

        empty_cwd = tmp_dir / "empty_boot_cwd"
        empty_cwd.mkdir()
        proc = subprocess.run(
            ["godot", "--headless", "--main-pack", str(pck_file), "--quit-after", "10"],
            cwd=str(empty_cwd),
            capture_output=True, text=True, timeout=60
        )
        out = (proc.stdout or "") + "\n" + (proc.stderr or "")
        if proc.returncode != 0:
            errs.append(f"Isolated .pck cold-boot exited {proc.returncode}:\n{out[-1200:]}")
        for line in out.splitlines():
            if "SCRIPT ERROR:" in line or "Parse Error:" in line or "Cannot load" in line or "Failed loading resource" in line:
                errs.append(f"Isolated .pck cold-boot error: {line}")
    return errs


def main():
    parser = argparse.ArgumentParser(description="Bellwater CI Verification Harness")
    parser.add_argument("--release", action="store_true", help="Enforce 24h clock + macOS release bundle")
    parser.add_argument("--check-bundle", action="store_true", help="Verify macOS Universal .app bundle & isolated .pck cold-boot")
    parser.add_argument("--skip-godot", action="store_true", help="Skip headless Godot test suite")
    args = parser.parse_args()

    results = []

    gd_errs = check_gdscript_hygiene()
    results.append(("L1_gdscript_hygiene", gd_errs))

    dlg_errs, word_count = check_json_and_dialogue_craft()
    results.append((f"L2_dialogue_and_data_craft ({word_count} words)", dlg_errs))

    fa_errs = check_fonts_and_audio()
    results.append(("L3_fonts_and_soundfont_audio", fa_errs))

    geo_errs = check_map_geometry_and_sprites()
    results.append(("L3b_map_geometry_and_chroma", geo_errs))

    if not args.skip_godot:
        g_errs = run_godot_suite()
        results.append(("L4_godot_headless_suite", g_errs))

    if args.check_bundle or args.release:
        b_errs = check_macos_release_bundle()
        results.append(("L5_macos_bundle_and_pck_boot", b_errs))

    if args.release:
        c_proc = subprocess.run(
            ["python3", str(ROOT / "harness" / "clock.py"), "--require-complete"],
            capture_output=True, text=True
        )
        c_errs = [] if c_proc.returncode == 0 else [c_proc.stderr.strip() or c_proc.stdout.strip()]
        results.append(("L5_clock_24h", c_errs))

    failed = False
    for name, errs in results:
        if errs:
            failed = True
            print(f"[FAIL] {name} ({len(errs)} issues)")
            for e in errs[:15]:
                print(f"   - {e}")
        else:
            print(f"[PASS] {name}")

    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
