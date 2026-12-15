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
    return errors, total_dialogue_words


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


def main():
    parser = argparse.ArgumentParser(description="Bellwater CI Verification Harness")
    parser.add_argument("--release", action="store_true", help="Enforce 24h clock + macOS release bundle")
    parser.add_argument("--skip-godot", action="store_true", help="Skip headless Godot test suite")
    args = parser.parse_args()

    results = []

    gd_errs = check_gdscript_hygiene()
    results.append(("L1_gdscript_hygiene", gd_errs))

    dlg_errs, word_count = check_json_and_dialogue_craft()
    results.append((f"L2_dialogue_and_data_craft ({word_count} words)", dlg_errs))

    fa_errs = check_fonts_and_audio()
    results.append(("L3_fonts_and_soundfont_audio", fa_errs))

    if not args.skip_godot:
        g_errs = run_godot_suite()
        results.append(("L4_godot_headless_suite", g_errs))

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
