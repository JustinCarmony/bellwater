#!/usr/bin/env python3
"""24-Hour Wall-Clock Tracker for Bellwater (Godot 4.7.2)."""
import argparse
import json
import sys
import time
from pathlib import Path

CLOCK_FILE = Path(__file__).resolve().parent / "clock_state.json"
TARGET_HOURS = 24.0


def load_state():
    if not CLOCK_FILE.exists():
        return None
    return json.loads(CLOCK_FILE.read_text(encoding="utf-8"))


def init_clock():
    if CLOCK_FILE.exists():
        state = load_state()
        print(f"Clock already initialized at {state['started_iso']} (epoch {state['started_epoch']})")
        return state
    now = time.time()
    state = {
        "project": "bellwater",
        "started_epoch": now,
        "started_iso": time.strftime("%Y-%m-%dT%H:%M:%S%z", time.localtime(now)),
        "target_hours": TARGET_HOURS,
        "milestones": [],
    }
    CLOCK_FILE.write_text(json.dumps(state, indent=2) + "\n", encoding="utf-8")
    print(f"Initialized 24h clock at {state['started_iso']} (epoch {now:.2f})")
    return state


def elapsed_hours(state):
    return (time.time() - float(state["started_epoch"])) / 3600.0


def main():
    parser = argparse.ArgumentParser(description="Bellwater 24-hour clock")
    parser.add_argument("--init", action="store_true", help="Initialize clock if unset")
    parser.add_argument("--milestone", type=str, default="", help="Record a milestone label")
    parser.add_argument("--require-complete", action="store_true", help="Exit nonzero if < 24.0h elapsed")
    parser.add_argument("--json", action="store_true", help="Output JSON status")
    args = parser.parse_args()

    if args.init:
        state = init_clock()
    else:
        state = load_state()
        if state is None:
            print("ERROR: Clock not initialized. Run clock.py --init first.", file=sys.stderr)
            sys.exit(1)

    hrs = elapsed_hours(state)
    rem = max(0.0, float(state.get("target_hours", TARGET_HOURS)) - hrs)

    if args.milestone:
        state.setdefault("milestones", []).append({
            "label": args.milestone,
            "elapsed_hours": round(hrs, 3),
            "timestamp": time.strftime("%Y-%m-%dT%H:%M:%S%z", time.localtime()),
        })
        CLOCK_FILE.write_text(json.dumps(state, indent=2) + "\n", encoding="utf-8")

    info = {
        "elapsed_hours": round(hrs, 4),
        "remaining_hours": round(rem, 4),
        "target_hours": float(state.get("target_hours", TARGET_HOURS)),
        "complete": hrs >= float(state.get("target_hours", TARGET_HOURS)),
        "started_iso": state["started_iso"],
        "milestones_count": len(state.get("milestones", [])),
    }

    if args.json:
        print(json.dumps(info, indent=2))
    else:
        print(
            f"Bellwater Clock: {info['elapsed_hours']:.2f}h / {info['target_hours']:.1f}h "
            f"(remaining: {info['remaining_hours']:.2f}h, complete={info['complete']})"
        )

    if args.require_complete and not info["complete"]:
        print(
            f"FAIL: Only {info['elapsed_hours']:.2f}h elapsed; >= {info['target_hours']:.1f}h required for release.",
            file=sys.stderr,
        )
        sys.exit(2)


if __name__ == "__main__":
    main()
