#!/usr/bin/env python3
"""
Bellwater Phase 2 Complete Soundtrack (11 additional SoundFont .ogg tracks -> 14 total)
+ 5 additional tactile Foley SFX (steel_draw, wood_token, valve_turn, recruit_fanfare, victory_chime).
All rendered at 44.1 kHz via TinySoundFont + TimGM6mb.sf2 with folded seamless loop tails!
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "audio"))
import build_audio as ba


def _compose_template(
    mid_path: Path,
    bpm: float,
    time_sig_beats: float,
    bars: list,
    lead_prog: int,
    lead_seq: list,
    counter_prog: int,
    counter_seq: list,
    chord_prog: int,
    bass_prog: int,
    use_perc: str = "none",
    use_bell: bool = False,
):
    tpq = 480
    meta = ba.MidiTrack("Meta")
    meta.tempo(0, bpm)

    ch_tr = ba.MidiTrack("Harmony")
    ld_tr = ba.MidiTrack("Lead")
    ct_tr = ba.MidiTrack("Counter")
    bs_tr = ba.MidiTrack("Bass")
    pc_tr = ba.MidiTrack("Percussion")
    bl_tr = ba.MidiTrack("Bell")

    ch_tr.program(0, 0, chord_prog); ch_tr.cc(0, 0, 7, 82); ch_tr.cc(0, 0, 10, 46); ch_tr.cc(0, 0, 91, 55)
    ld_tr.program(0, 1, lead_prog);  ld_tr.cc(0, 1, 7, 102); ld_tr.cc(0, 1, 10, 66); ld_tr.cc(0, 1, 91, 62)
    ct_tr.program(0, 2, counter_prog); ct_tr.cc(0, 2, 7, 78); ct_tr.cc(0, 2, 10, 78); ct_tr.cc(0, 2, 91, 60)
    bs_tr.program(0, 3, bass_prog);  bs_tr.cc(0, 3, 7, 88); bs_tr.cc(0, 3, 10, 56); bs_tr.cc(0, 3, 91, 45)
    pc_tr.cc(0, 9, 7, 74); pc_tr.cc(0, 9, 91, 42)
    bl_tr.program(0, 4, 14); bl_tr.cc(0, 4, 7, 66); bl_tr.cc(0, 4, 10, 64); bl_tr.cc(0, 4, 91, 92)

    for bar, (bass_note, triad) in enumerate(bars):
        b = bar * time_sig_beats
        if time_sig_beats == 3.0:
            ba.add_arpeggio(ch_tr, 0, triad, b, 3.0, step=0.5, vel=64, tpq=tpq)
            bs_tr.note(int(b * tpq), int(2.7 * tpq), 3, ba.n(bass_note) + 12, 78)
        else:
            if use_perc in ("march", "boss", "duel"):
                for step in range(8):
                    t = b + step * 0.5
                    vel = 82 if step in (0, 3, 6) else 62
                    ch_tr.note(int(t * tpq), int(0.36 * tpq), 0, ba.n(triad[step % len(triad)]), vel)
                bs_tr.note(int(b * tpq), int(1.8 * tpq), 3, ba.n(bass_note) + 12, 86)
                bs_tr.note(int((b + 2.0) * tpq), int(1.8 * tpq), 3, ba.n(bass_note) + 12, 78)
            else:
                ba.add_arpeggio(ch_tr, 0, triad + [triad[1]], b, 4.0, step=0.5, vel=64, tpq=tpq)
                bs_tr.note(int(b * tpq), int(3.75 * tpq), 3, ba.n(bass_note) + 12, 76)

        if use_perc == "light":
            pc_tr.note(int(b * tpq), 110, 9, 54, 44)
            pc_tr.note(int((b + 1.5) * tpq), 90, 9, 70, 36)
            if time_sig_beats >= 4.0:
                pc_tr.note(int((b + 2.0) * tpq), 110, 9, 54, 40)
        elif use_perc == "march":
            for s in range(4):
                pc_tr.note(int((b + s) * tpq), 120, 9, 36 if s % 2 == 0 else 38, 80 if s == 0 else 68)
            pc_tr.note(int((b + 3.5) * tpq), 90, 9, 38, 62)
        elif use_perc == "duel":
            for s in range(8):
                t = int((b + s * 0.5) * tpq)
                if s in (0, 3, 6):
                    pc_tr.note(t, 110, 9, 36, 86)
                if s in (2, 5, 7):
                    pc_tr.note(t, 90, 9, 37, 74)  # rimshot flamenco drive!
        elif use_perc == "boss":
            for s in range(8):
                t = int((b + s * 0.5) * tpq)
                if s in (0, 2, 4, 5):
                    pc_tr.note(t, 130, 9, 36, 98)
                if s in (2, 6):
                    pc_tr.note(t, 120, 9, 38, 92)
                pc_tr.note(t, 80, 9, 42, 60)
            if bar % 8 == 0:
                pc_tr.note(int(b * tpq), 320, 9, 49, 92)

        if use_bell and bar % 8 == 0:
            bl_tr.note(int(b * tpq), int(3.2 * tpq), 4, ba.n(triad[-1]) + 12, 62)

    ba.add_melody(ld_tr, 1, lead_seq, 0.0, tpq=tpq, vel_base=88, gate=0.92, humanize_seed=7)
    if counter_seq:
        ba.add_melody(ct_tr, 2, counter_seq, 0.0, tpq=tpq, vel_base=74, gate=0.94, humanize_seed=13)
    ba.write_midi(mid_path, [meta, ch_tr, ld_tr, ct_tr, bs_tr, pc_tr, bl_tr], tpq=tpq)


def build_phase2_music():
    # 1. sluice_road (112 BPM 4/4, A Major sunlit travel march: Nylon Guitar + Oboe + Pizzicato)
    bars_road = [
        ("A2", ["A3", "C#4", "E4"]), ("E2", ["G#3", "B3", "E4"]),
        ("F#2", ["A3", "C#4", "F#4"]), ("D2", ["F#3", "A3", "D4"]),
        ("A2", ["A3", "C#4", "E4"]), ("D2", ["F#3", "A3", "D4"]),
        ("B2", ["B3", "D4", "F#4"]), ("E2", ["G#3", "B3", "E4"]),
    ] * 2
    lead_road = [
        ("E5", 1.0, 2), ("F#5", 0.5, 4), ("E5", 0.5, 2), ("C#5", 1.0, 0), ("A4", 1.0, -2),
        ("B4", 1.5, 0), ("C#5", 0.5, 2), ("E5", 2.0, 4),
        ("F#5", 1.0, 6), ("A5", 1.0, 10), ("G#5", 0.5, 6), ("F#5", 0.5, 4), ("E5", 1.0, 2),
        ("D5", 2.0, 0), ("F#5", 1.0, 4), ("E5", 1.0, 2),
        ("C#5", 1.0, 0), ("E5", 1.0, 4), ("A5", 1.5, 10), ("F#5", 0.5, 6),
        ("D5", 1.0, 2), ("F#5", 1.0, 6), ("E5", 1.0, 4), ("D5", 1.0, 0),
        ("B4", 1.5, 0), ("C#5", 0.5, 2), ("D5", 1.0, 4), ("F#5", 1.0, 6),
        ("E5", 3.0, 4), (None, 1.0),
    ] * 2
    ba.render_track("sluice_road", lambda p: _compose_template(
        p, 112.0, 4.0, bars_road, 68, lead_road, 73, [(None, 32.0)] + lead_road[:12], 24, 45, "light"
    ), reverb_wet="0.24", loop_sec=64.0 * 60.0 / 112.0)

    # 2. bellwater_keep (84 BPM 4/4, F Major proud abbey home: Harp + Solo Cello + Warm Strings + Bell)
    bars_keep = [
        ("F2", ["F3", "A3", "C4"]), ("C2", ["G3", "C4", "E4"]),
        ("D2", ["F3", "A3", "D4"]), ("Bb1", ["F3", "Bb3", "D4"]),
        ("F2", ["F3", "A3", "C4"]), ("G2", ["G3", "Bb3", "D4"]),
        ("C2", ["G3", "C4", "E4"]), ("C2", ["G3", "Bb3", "E4"]),
        ("D2", ["F3", "A3", "D4"]), ("Bb1", ["F3", "Bb3", "D4"]),
        ("C2", ["G3", "C4", "E4"]), ("F2", ["F3", "A3", "C4"]),
        ("Bb1", ["F3", "Bb3", "D4"]), ("G2", ["G3", "Bb3", "D4"]),
        ("C2", ["G3", "C4", "E4"]), ("F2", ["F3", "A3", "C4"]),
    ]
    lead_keep = [
        ("C5", 1.5, 0), ("D5", 0.5, 2), ("F5", 1.0, 6), ("A5", 1.0, 10),
        ("G5", 2.0, 6), ("E5", 1.0, 2), ("C5", 1.0, 0),
        ("D5", 1.5, 2), ("E5", 0.5, 4), ("F5", 1.0, 6), ("D5", 1.0, 2),
        ("Bb4", 3.0, -2), (None, 1.0),
        ("A4", 1.0, -2), ("C5", 1.0, 2), ("F5", 1.5, 8), ("E5", 0.5, 4),
        ("D5", 1.5, 2), ("C5", 0.5, 0), ("Bb4", 2.0, -2),
        ("C5", 1.0, 2), ("D5", 1.0, 4), ("E5", 1.0, 6), ("G5", 1.0, 8),
        ("E5", 3.0, 4), (None, 1.0),
    ] * 2
    ba.render_track("bellwater_keep", lambda p: _compose_template(
        p, 84.0, 4.0, bars_keep, 73, lead_keep, 60, [(None, 32.0)] + [(x[0][:-1] + "4" if x[0] else None, x[1]) for x in lead_keep[:16]], 46, 42, "none", True
    ), reverb_wet="0.34", loop_sec=64.0 * 60.0 / 84.0)

    # 3. salt_pans (92 BPM 4/4, C Minor atmospheric coastal ruin dungeon: Harp + Flute + Muted Strings)
    bars_salt = [
        ("C2", ["C3", "Eb3", "G3"]), ("Ab1", ["Eb3", "Ab3", "C4"]),
        ("F2", ["F3", "Ab3", "C4"]), ("G2", ["D3", "G3", "B3"]),
        ("C2", ["C3", "G3", "Bb3"]), ("Eb2", ["Eb3", "G3", "Bb3"]),
        ("Ab1", ["Eb3", "Ab3", "C4"]), ("G2", ["D3", "G3", "B3"]),
    ] * 2
    lead_salt = [
        ("G5", 1.5, 0), ("F5", 0.5, -2), ("Eb5", 1.0, -2), ("D5", 1.0, -4),
        ("C5", 2.0, -4), ("Eb5", 1.0, 0), ("G5", 1.0, 4),
        ("Ab5", 1.5, 6), ("G5", 0.5, 2), ("F5", 1.0, 0), ("Eb5", 1.0, -2),
        ("D5", 3.0, -4), (None, 1.0),
        ("G5", 1.0, 2), ("Bb5", 1.0, 6), ("Ab5", 1.0, 4), ("G5", 1.0, 2),
        ("Eb5", 2.0, 0), ("F5", 1.0, 2), ("G5", 1.0, 4),
        ("Ab5", 1.5, 6), ("F5", 0.5, 2), ("Eb5", 1.0, 0), ("D5", 1.0, -2),
        ("C5", 3.0, -4), (None, 1.0),
    ] * 2
    ba.render_track("salt_pans", lambda p: _compose_template(
        p, 92.0, 4.0, bars_salt, 73, lead_salt, 48, [], 46, 42, "none", True
    ), reverb_wet="0.38", loop_sec=64.0 * 60.0 / 92.0)

    # 4. highbridge_market (102 BPM 3/4, A Minor tense occupied canal town: Accordion + Clarinet + Guitar)
    bars_hb = [
        ("A2", ["A3", "C4", "E4"]), ("E2", ["G#3", "B3", "E4"]),
        ("F2", ["A3", "C4", "F4"]), ("C2", ["G3", "C4", "E4"]),
        ("D2", ["A3", "D4", "F4"]), ("A2", ["A3", "C4", "E4"]),
        ("B2", ["B3", "D4", "F4"]), ("E2", ["G#3", "B3", "E4"]),
    ] * 2
    lead_hb = [
        ("E5", 1.5, 2), ("F5", 0.5, 4), ("E5", 1.0, 0),
        ("D5", 1.5, 0), ("C5", 0.5, -2), ("B4", 1.0, -4),
        ("C5", 1.5, 0), ("A4", 1.5, -4),
        ("E5", 2.0, 2), (None, 1.0),
        ("F5", 1.0, 4), ("E5", 1.0, 2), ("D5", 1.0, 0),
        ("C5", 1.5, 0), ("B4", 0.5, -2), ("A4", 1.0, -4),
        ("B4", 1.5, -2), ("D5", 1.5, 2),
        ("E5", 2.5, 4), (None, 0.5),
    ] * 2
    ba.render_track("highbridge_market", lambda p: _compose_template(
        p, 102.0, 3.0, bars_hb, 71, lead_hb, 21, [(None, 24.0)] + lead_hb[:16], 24, 45, "light"
    ), reverb_wet="0.26", loop_sec=48.0 * 60.0 / 102.0)

    # 5. sluice_citadel (116 BPM 4/4, D Minor solemn fortress march: Brass + Strings + Timpani)
    bars_cit = [
        ("D2", ["D3", "F3", "A3"]), ("Bb1", ["D3", "F3", "Bb3"]),
        ("G2", ["G3", "Bb3", "D4"]), ("A2", ["E3", "A3", "C#4"]),
        ("D2", ["D3", "F3", "A3"]), ("C2", ["E3", "G3", "C4"]),
        ("Bb1", ["F3", "Bb3", "D4"]), ("A2", ["E3", "A3", "C#4"]),
    ] * 2
    lead_cit = [
        ("D5", 1.5, 4), ("E5", 0.5, 6), ("F5", 1.0, 8), ("A5", 1.0, 12),
        ("G5", 1.5, 8), ("F5", 0.5, 6), ("D5", 2.0, 4),
        ("Bb4", 1.0, 2), ("D5", 1.0, 6), ("G5", 1.5, 10), ("F5", 0.5, 8),
        ("E5", 3.0, 6), (None, 1.0),
        ("A5", 1.5, 12), ("G5", 0.5, 10), ("F5", 1.0, 8), ("E5", 1.0, 6),
        ("G5", 1.5, 10), ("E5", 0.5, 6), ("C5", 2.0, 4),
        ("D5", 1.0, 6), ("F5", 1.0, 8), ("E5", 1.0, 6), ("D5", 1.0, 4),
        ("C#5", 3.0, 8), (None, 1.0),
    ] * 2
    ba.render_track("sluice_citadel", lambda p: _compose_template(
        p, 116.0, 4.0, bars_cit, 60, lead_cit, 48, [], 48, 43, "march", True
    ), reverb_wet="0.30", loop_sec=64.0 * 60.0 / 116.0)

    # 6. boss_leviathan (154 BPM 4/4, E Minor towering boss clash!)
    bars_boss = [
        ("E2", ["E3", "G3", "B3"]), ("F2", ["F3", "A3", "C4"]),
        ("E2", ["E3", "G3", "B3"]), ("D2", ["D3", "F#3", "A3"]),
        ("C2", ["C3", "E3", "G3"]), ("D2", ["D3", "F#3", "A3"]),
        ("B1", ["B2", "D#3", "F#3"]), ("B1", ["B2", "F#3", "B3"]),
    ] * 2
    lead_boss = [
        ("E5", 0.5, 10), ("B5", 1.0, 14), ("A5", 0.5, 10), ("G5", 1.0, 10), ("F#5", 1.0, 8),
        ("F5", 1.5, 12), ("E5", 0.5, 8), ("C5", 2.0, 6),
        ("E5", 0.5, 10), ("G5", 0.5, 10), ("B5", 1.0, 14), ("C6", 1.0, 16), ("B5", 1.0, 12),
        ("A5", 1.5, 10), ("F#5", 0.5, 8), ("D5", 2.0, 6),
        ("G5", 1.0, 10), ("A5", 0.5, 12), ("B5", 1.5, 14), ("G5", 1.0, 10),
        ("A5", 1.0, 12), ("F#5", 1.0, 10), ("D5", 2.0, 8),
        ("F#5", 1.5, 12), ("G5", 0.5, 12), ("A5", 1.0, 14), ("B5", 1.0, 16),
        ("D#6", 3.0, 16), (None, 1.0),
    ] * 2
    ba.render_track("boss_leviathan", lambda p: _compose_template(
        p, 154.0, 4.0, bars_boss, 56, lead_boss, 40, lead_boss, 48, 43, "boss"
    ), reverb_wet="0.24", loop_sec=64.0 * 60.0 / 154.0)

    # 7. duel_honor (132 BPM 4/4, A Phrygian/Minor tense 1v1 duel: Violin + Flamenco Guitar + Rimshot)
    bars_dh = [
        ("A2", ["A3", "C4", "E4"]), ("Bb2", ["Bb3", "D4", "F4"]),
        ("A2", ["A3", "C#4", "E4"]), ("G2", ["G3", "Bb3", "D4"]),
        ("F2", ["F3", "A3", "C4"]), ("E2", ["E3", "G#3", "B3"]),
        ("D2", ["D3", "F3", "A3"]), ("E2", ["E3", "G#3", "B3"]),
    ] * 2
    lead_dh = [
        ("E5", 1.0, 8), ("F5", 0.5, 10), ("E5", 0.5, 6), ("D5", 1.0, 4), ("C5", 1.0, 4),
        ("D5", 1.5, 8), ("Bb4", 0.5, 4), ("A4", 2.0, 2),
        ("A4", 0.5, 4), ("C#5", 0.5, 8), ("E5", 1.0, 10), ("G5", 1.0, 12), ("F5", 1.0, 8),
        ("E5", 2.0, 8), ("D5", 2.0, 4),
        ("F5", 1.0, 10), ("A5", 1.5, 14), ("G5", 0.5, 10), ("F5", 1.0, 8),
        ("E5", 1.5, 10), ("D5", 0.5, 6), ("B4", 2.0, 4),
        ("D5", 1.0, 6), ("F5", 1.0, 10), ("E5", 1.0, 8), ("D5", 1.0, 6),
        ("E5", 3.0, 10), (None, 1.0),
    ] * 2
    ba.render_track("duel_honor", lambda p: _compose_template(
        p, 132.0, 4.0, bars_dh, 40, lead_dh, 24, [], 24, 42, "duel"
    ), reverb_wet="0.22", loop_sec=64.0 * 60.0 / 132.0)

    # 8. duel_nadia (124 BPM 4/4, D Minor emotional climactic duel: Solo Cello + Flute duet)
    bars_dn = [
        ("D2", ["D3", "F3", "A3"]), ("C2", ["C3", "E3", "G3"]),
        ("Bb1", ["Bb2", "D3", "F3"]), ("A1", ["A2", "C#3", "E3"]),
        ("G2", ["G3", "Bb3", "D4"]), ("D2", ["D3", "F3", "A3"]),
        ("Bb1", ["Bb2", "D3", "F3"]), ("A1", ["A2", "E3", "A3"]),
    ] * 2
    lead_dn = [
        ("A5", 1.5, 10), ("G5", 0.5, 8), ("F5", 1.0, 6), ("E5", 1.0, 4),
        ("G5", 1.5, 8), ("E5", 0.5, 4), ("C5", 2.0, 2),
        ("D5", 1.0, 4), ("F5", 1.0, 8), ("A5", 1.5, 12), ("G5", 0.5, 8),
        ("E5", 3.0, 6), (None, 1.0),
        ("Bb5", 1.5, 12), ("A5", 0.5, 10), ("G5", 1.0, 8), ("F5", 1.0, 6),
        ("A5", 1.5, 12), ("F5", 0.5, 8), ("D5", 2.0, 4),
        ("F5", 1.0, 8), ("G5", 1.0, 10), ("F5", 1.0, 8), ("E5", 1.0, 6),
        ("D5", 3.0, 4), (None, 1.0),
    ] * 2
    ba.render_track("duel_nadia", lambda p: _compose_template(
        p, 124.0, 4.0, bars_dn, 40, lead_dn, 73, [(None, 32.0)] + lead_dn[:20], 48, 42, "march", True
    ), reverb_wet="0.30", loop_sec=64.0 * 60.0 / 124.0)

    # 9. warroom_table (122 BPM 4/4, G Minor strategic tabletop campaign: Harpsichord + French Horn + Snare)
    bars_wr = [
        ("G2", ["G3", "Bb3", "D4"]), ("F2", ["F3", "A3", "C4"]),
        ("Eb2", ["Eb3", "G3", "Bb3"]), ("D2", ["D3", "F#3", "A3"]),
        ("G2", ["G3", "Bb3", "D4"]), ("C2", ["C3", "Eb3", "G3"]),
        ("D2", ["D3", "F#3", "A3"]), ("G2", ["G3", "Bb3", "D4"]),
    ] * 2
    lead_wr = [
        ("D5", 1.0, 6), ("G5", 1.5, 10), ("F5", 0.5, 6), ("Eb5", 1.0, 4),
        ("C5", 1.0, 4), ("F5", 1.5, 8), ("Eb5", 0.5, 6), ("D5", 1.0, 4),
        ("Bb4", 1.0, 2), ("Eb5", 1.5, 8), ("D5", 0.5, 6), ("C5", 1.0, 4),
        ("D5", 3.0, 8), (None, 1.0),
        ("G5", 1.0, 10), ("A5", 0.5, 12), ("Bb5", 1.5, 14), ("A5", 1.0, 10),
        ("G5", 1.5, 10), ("Eb5", 0.5, 6), ("C5", 2.0, 4),
        ("D5", 1.0, 6), ("F#5", 1.0, 10), ("A5", 1.0, 12), ("F#5", 1.0, 10),
        ("G5", 3.0, 10), (None, 1.0),
    ] * 2
    ba.render_track("warroom_table", lambda p: _compose_template(
        p, 122.0, 4.0, bars_wr, 60, lead_wr, 6, [], 6, 45, "march"
    ), reverb_wet="0.24", loop_sec=64.0 * 60.0 / 122.0)

    # 10. hearth_evening (74 BPM 4/4, C Major warm fireside quiet theme: Solo Guitar + Warm Cello)
    bars_he = [
        ("C2", ["C3", "G3", "E4"]), ("A2", ["A3", "E4", "C4"]),
        ("F2", ["F3", "C4", "A4"]), ("G2", ["G3", "D4", "B4"]),
        ("E2", ["E3", "B3", "G4"]), ("A2", ["A3", "E4", "C4"]),
        ("D2", ["D3", "A3", "F4"]), ("G2", ["G3", "D4", "B4"]),
    ] * 2
    lead_he = [
        ("E4", 1.5, 0), ("G4", 0.5, 2), ("C5", 1.5, 6), ("B4", 0.5, 2),
        ("A4", 2.0, 0), ("E4", 2.0, -4),
        ("F4", 1.5, 0), ("A4", 0.5, 2), ("G4", 1.0, 2), ("F4", 1.0, 0),
        ("G4", 3.0, 2), (None, 1.0),
        ("B4", 1.5, 4), ("C5", 0.5, 6), ("D5", 1.0, 6), ("B4", 1.0, 2),
        ("C5", 2.0, 4), ("A4", 2.0, 0),
        ("F4", 1.0, 0), ("A4", 1.0, 2), ("G4", 1.0, 2), ("E4", 1.0, 0),
        ("D4", 3.0, -2), (None, 1.0),
    ] * 2
    ba.render_track("hearth_evening", lambda p: _compose_template(
        p, 74.0, 4.0, bars_he, 42, lead_he, 73, [], 24, 42, "none"
    ), reverb_wet="0.32", loop_sec=64.0 * 60.0 / 74.0)

    # 11. ending_dawn (80 BPM 4/4, D Major coastal sunrise epilogue: Full Strings + Flute + Harp + Bell)
    bars_end = [
        ("D2", ["D3", "F#3", "A3"]), ("A2", ["E3", "A3", "C#4"]),
        ("B2", ["F#3", "B3", "D4"]), ("G2", ["G3", "B3", "D4"]),
        ("D2", ["D3", "F#3", "A3"]), ("G2", ["G3", "B3", "D4"]),
        ("E2", ["E3", "G3", "B3"]), ("A2", ["E3", "A3", "C#4"]),
    ] * 2
    lead_end = [
        ("F#5", 1.5, 4), ("G5", 0.5, 6), ("A5", 1.5, 10), ("D5", 0.5, 2),
        ("E5", 2.0, 4), ("C#5", 1.0, 2), ("A4", 1.0, 0),
        ("B4", 1.5, 2), ("D5", 0.5, 4), ("F#5", 1.0, 8), ("E5", 1.0, 6),
        ("D5", 3.0, 4), (None, 1.0),
        ("A5", 1.5, 10), ("B5", 0.5, 12), ("A5", 1.0, 10), ("F#5", 1.0, 6),
        ("G5", 1.5, 8), ("F#5", 0.5, 6), ("D5", 2.0, 4),
        ("E5", 1.0, 6), ("G5", 1.0, 8), ("F#5", 1.0, 8), ("E5", 1.0, 6),
        ("D5", 3.0, 4), (None, 1.0),
    ] * 2
    ba.render_track("ending_dawn", lambda p: _compose_template(
        p, 80.0, 4.0, bars_end, 73, lead_end, 48, lead_end, 46, 42, "none", True
    ), reverb_wet="0.36", loop_sec=64.0 * 60.0 / 80.0)


def build_phase2_sfx():
    # Crisp dedicated steel-draw SFX (for Nadia & 1v1 Duels!)
    ba.render_sf2_sfx("steel_draw", 46, 0, [(0.0, 0.09, ba.n("E6"), 102), (0.04, 0.16, ba.n("B6"), 114)], tail=0.30, af="highpass=f=1100,aecho=0.8:0.7:18:0.25")
    # Carved wooden token placement clack (War-Room tabletop!)
    ba.render_sf2_sfx("wood_token", 115, 0, [(0.0, 0.05, 62, 114), (0.03, 0.06, 56, 86)], tail=0.16, af="lowpass=f=1400")
    # Heavy iron sluice valve turning groan (Salt Pans puzzle!)
    ba.render_sf2_sfx("valve_turn", 47, 0, [(0.0, 0.22, ba.n("D2") + 12, 108), (0.14, 0.25, ba.n("C2") + 12, 102)], tail=0.45, af="lowpass=f=700")
    # Warm companion recruitment chime fanfare
    ba.render_sf2_sfx("recruit_fanfare", 46, 0, [
        (0.0, 0.16, ba.n("D5"), 94), (0.10, 0.16, ba.n("F#5"), 98),
        (0.20, 0.18, ba.n("A5"), 104), (0.30, 0.45, ba.n("D6"), 112)
    ], tail=0.75, af="aecho=0.85:0.8:45|90:0.35|0.2")
    # Crisp victory chime
    ba.render_sf2_sfx("victory_chime", 60, 0, [
        (0.0, 0.15, ba.n("G4"), 100), (0.12, 0.15, ba.n("B4"), 106),
        (0.24, 0.48, ba.n("D5"), 114)
    ], tail=0.70, af="aecho=0.85:0.75:45:0.3")


if __name__ == "__main__":
    build_phase2_music()
    build_phase2_sfx()
    print("PHASE2_AUDIO_COMPLETE")
