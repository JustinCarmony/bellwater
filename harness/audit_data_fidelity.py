#!/usr/bin/env python3
"""
Bellwater Phase 3 Forensic Audit: JSON-to-Engine Silent No-Op & Reachability Auditor.
Verifies:
1. Every dialogue scene in data/dialogue/*.json is reachable from maps, encounters, duels, war_battles, or other scenes.
2. Every encounter in data/enemies.json is triggered by at least one dialogue scene.
3. Every duel in data/duels/duels.json and war_battle in data/warroom/war_battles.json is triggered.
4. Every item in data/items.json is obtainable (starting inventory, shop, or gift).
5. Every seal in data/seals.json is assigned to at least one companion.
6. Every character in data/characters.json is either a starter or recruited by a reachable dialogue scene.
7. Every music track in assets/audio/music/ is referenced by at least one map, encounter, duel, war_battle, or UI screen.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data"
SRC = ROOT / "src"


def load_json(p: Path):
    return json.loads(p.read_text(encoding="utf-8"))


def main():
    issues = []

    chars = load_json(DATA / "characters.json")["characters"]
    seals_data = load_json(DATA / "seals.json")
    seals = seals_data["seals"]
    pair_arts = seals_data["pair_arts"]
    items = load_json(DATA / "items.json")["items"]
    en_data = load_json(DATA / "enemies.json")
    enemies = en_data["enemies"]
    encounters = en_data["encounters"]
    duels = load_json(DATA / "duels" / "duels.json")["duels"]
    wars = load_json(DATA / "warroom" / "war_battles.json")["war_battles"]

    maps = {p.stem: load_json(p) for p in sorted((DATA / "maps").glob("*.json"))}
    dialogues = {}
    for p in sorted((DATA / "dialogue").glob("*.json")):
        d = load_json(p)
        for sid, sc in d.get("scenes", {}).items():
            if sid in dialogues:
                issues.append(f"Duplicate dialogue scene id: {sid}")
            dialogues[sid] = sc

    # Collect flags set before entering a map via war battle post_dialogue
    war_arrival_flags = {}
    for wb in wars.values():
        rmap = wb.get("return_map", "")
        pd = wb.get("post_dialogue", "")
        if rmap and pd in dialogues:
            sflags = {st.get("flag", "") for st in dialogues[pd].get("steps", []) if st.get("type") == "set_flag"}
            war_arrival_flags.setdefault(rmap, set()).update(sflags)

    # Collect entry-point dialogue scenes
    roots = set()
    for mid, md in maps.items():
        oec = md.get("on_enter_cutscene", {})
        if oec.get("dialogue_id"):
            fns = oec.get("flag_not_set", "")
            if fns and fns in war_arrival_flags.get(mid, set()):
                issues.append(f"Map {mid} on_enter_cutscene '{oec['dialogue_id']}' is shadowed by flag '{fns}' set on arrival")
            else:
                roots.add(oec["dialogue_id"])
        for npc in md.get("npcs", []):
            if npc.get("dialogue_id"):
                roots.add(npc["dialogue_id"])
        for ex in md.get("exits", []):
            if ex.get("dialogue_id"):
                roots.add(ex["dialogue_id"])
    for enc in encounters.values():
        if enc.get("post_dialogue"):
            roots.add(enc["post_dialogue"])
    for du in duels.values():
        if du.get("post_dialogue"):
            roots.add(du["post_dialogue"])
    for wb in wars.values():
        if wb.get("post_dialogue"):
            roots.add(wb["post_dialogue"])

    # BFS over dialogue graph
    visited = set()
    queue = list(roots)
    used_encounters = set()
    used_duels = set()
    used_wars = set()
    recruited_chars = {"tomas", "nadia", "bram", "sera"}
    used_items = set()

    while queue:
        sid = queue.pop(0)
        if sid in visited or sid not in dialogues:
            if sid and sid not in dialogues:
                issues.append(f"Broken dialogue scene reference: {sid}")
            continue
        visited.add(sid)
        for st in dialogues[sid].get("steps", []):
            t = st.get("type", "")
            if t in ("jump_scene", "jump_if_flag", "jump_if_all_flags"):
                nxt = st.get("scene", "")
                if nxt:
                    queue.append(nxt)
            elif t == "choice":
                for opt in st.get("options", []):
                    if opt.get("next_scene"):
                        queue.append(opt["next_scene"])
                    if opt.get("return_scene"):
                        queue.append(opt["return_scene"])
                    if opt.get("item_id"):
                        used_items.add(opt["item_id"])
            elif t == "start_battle":
                used_encounters.add(st.get("encounter_id", ""))
            elif t == "start_duel":
                used_duels.add(st.get("duel_id", ""))
            elif t == "start_warroom":
                used_wars.add(st.get("war_id", ""))
            elif t == "recruit":
                recruited_chars.add(st.get("hero_id", ""))
            elif t == "give_item":
                used_items.add(st.get("item_id", ""))

    # 1. Orphan dialogue scenes
    for sid in sorted(dialogues.keys()):
        if sid not in visited:
            issues.append(f"Unreachable/orphan dialogue scene: {sid}")

    # 2. Unwired encounters / enemies / duels / war battles
    used_enemies = set()
    for eid in sorted(encounters.keys()):
        if eid not in used_encounters:
            issues.append(f"Unwired battle encounter: {eid}")
        for ent in encounters[eid].get("enemies", []):
            used_enemies.add(ent.get("id", ""))
    for enid in sorted(enemies.keys()):
        if enid not in used_enemies:
            issues.append(f"Unused enemy definition: {enid}")
    for did in sorted(duels.keys()):
        if did not in used_duels:
            issues.append(f"Unwired duel: {did}")
    for wid in sorted(wars.keys()):
        if wid not in used_wars:
            issues.append(f"Unwired war battle: {wid}")

    # 3. Unrecruitable companions / unused seals / unused items
    used_seals = {c.get("default_seal", "") for c in chars.values()}
    for cid in sorted(chars.keys()):
        if cid not in recruited_chars:
            issues.append(f"Unrecruitable companion: {cid}")
    for sid in sorted(seals.keys()):
        if sid not in used_seals:
            issues.append(f"Unassigned Tide-Seal: {sid}")
    for iid in sorted(items.keys()):
        if iid not in used_items:
            issues.append(f"Unobtainable item (not in shop/gifts): {iid}")

    # 4. Pair art partner validation
    for pid, pa in pair_arts.items():
        for p in pa.get("partners", []):
            if p not in chars:
                issues.append(f"Pair art {pid} references unknown hero {p}")

    # 5. Audio track usage check
    src_text = "\n".join(p.read_text(encoding="utf-8") for p in SRC.rglob("*.gd"))
    data_text = "\n".join(p.read_text(encoding="utf-8") for p in DATA.rglob("*.json"))
    all_text = src_text + "\n" + data_text
    for ogg in sorted((ROOT / "assets" / "audio" / "music").glob("*.ogg")):
        if f'"{ogg.stem}"' not in all_text:
            issues.append(f"Unused music track: {ogg.name}")

    if issues:
        print(f"[AUDIT FAIL] {len(issues)} silent no-op / reachability issues:")
        for i in issues:
            print("  -", i)
        sys.exit(1)
    else:
        print(f"[AUDIT PASS] 100% data fidelity! {len(visited)}/{len(dialogues)} scenes reachable, "
              f"{len(used_encounters)}/{len(encounters)} encounters wired, {len(recruited_chars)}/{len(chars)} companions recruitable, "
              f"{len(used_duels)}/{len(duels)} duels, {len(used_wars)}/{len(wars)} war battles, 0 dead assets!")
        sys.exit(0)


if __name__ == "__main__":
    main()
