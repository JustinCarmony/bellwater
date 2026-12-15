# Bellwater

A hand-painted, sunlit ink-and-watercolor 2D political RPG built in Godot 4.7.2 for macOS, inspired by the spirit of classic ensemble war-and-home-base RPGs. *Bellwater* is a compact, complete single-act coastal campaign (~2.5–3.5 hours) with multiple endings and policy-reactive epilogues.

When the inland Margrave of Veren raises harbor tolls fivefold and seals the canal locks along the Brine Coast, lock-keeper's apprentice **Tomas** rallies **18 craftspeople, pilots, bakers, masons, and soldiers** into the ruined tidal-island abbey of **Bellwater Keep** — while his childhood friend **Nadia** tries to bargain peace from inside the Citadel.

## Highlights

- **Hand-Painted Ink-and-Watercolor World**: 8 sunlit Mediterranean coastal locations — Oakhaven Pier, The Lantern & Rope Inn, Sluice-Gate Road, a 3-tier growing Bellwater Keep, Bellwater Hearth & Strategy Hall, the flooded Salt Pans of Mire, Highbridge Market, and The Sluice Citadel.
- **18 Distinct Companions**: Every companion brings their real trade (smithy, bakery, chandlery, herb terrace, slipway, coastal skiff travel) and unlocks multi-companion Keep Hearth conversations as they gather.
- **6-Hero Front/Back Row Battles**: Reach-based melee/ranged rows (`Short`, `Med`, `Long`), Tide-Seals, Bonded Pair Arts with illustrated cut-ins, and towering multi-skill bosses (*Brine-Shell Matriarch*, *Iron Sluice-Ram*).
- **1v1 Spoken-Tell Duels**: Read Captain Henrik and Nadia's stance tells across escalating phases (`Strike > Wild Break > Defend > Strike`).
- **Illustrated Tabletop War-Room Battles**: Command harbor skiffs, crossbows, and sappers across a hand-painted coastal campaign map with live terrain bonuses, enemy intent previews, and objective-based victory/defeat conditions.
- **Sampled SoundFont Orchestration**: 14 looping acoustic/orchestral music tracks and 15 Foley SFX.
- **Multiple Outcomes & Policy-Reactive Epilogues**: Choose your trade concession at Margrave Aldric's Final Council (*Salt-for-Wheat* vs. *Joint Watch*) and earn *The Free Coast Compact* or *The Salt Truce* with custom companion epilogues.

## Playing on macOS (Apple Silicon & Intel Universal)

1. Unzip `export_builds/Bellwater-macOS.zip` to extract **`Bellwater.app`**.
2. Because this indie build is ad-hoc signed rather than Apple-notarized, run this one-time terminal command in the folder containing `Bellwater.app` before first launch:

```bash
xattr -cr "Bellwater.app" && codesign --force --deep --sign - "Bellwater.app"
```

3. Double-click **`Bellwater.app`** (or run `open Bellwater.app`). Supports Retina HiDPI displays (`16:9` and MacBook Pro `16:10`) with fullscreen toggle inside Title **`Settings`**.

## Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Move | `WASD` or Arrow Keys | Left Stick / D-Pad |
| Interact / Confirm | `E`, `Space`, or `Enter` | `A` / Cross |
| Bellwater Ledger (Party, Seals, Journal, Save/Load) | `M` or `Escape` (Overworld) | `Start` / `Y` |
| Close Menu / Cancel | `Escape` | `B` / Circle |

## Development & Verification

```bash
python3 harness/audit_data_fidelity.py
python3 harness/verify.py --check-bundle
```
