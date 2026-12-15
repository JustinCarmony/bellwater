#!/usr/bin/env python3
"""
Bellwater Audio Pipeline — Real Sampled General MIDI SoundFont (TinySoundFont + TimGM6mb.sf2)
+ FFmpeg hall reverb & loudness mastering into loopable .ogg music tracks and tactile Foley SFX.
ZERO SciPy/NumPy sine-wave music!
"""
import math
import os
import struct
import subprocess
import sys
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
AUDIO_TOOLS = ROOT / "tools" / "audio"
MIDI2WAV = AUDIO_TOOLS / "midi2wav"
SF2_PATH = AUDIO_TOOLS / "TimGM6mb.sf2"
MUSIC_DIR = ROOT / "assets" / "audio" / "music"
SFX_DIR = ROOT / "assets" / "audio" / "sfx"
TMP_DIR = AUDIO_TOOLS / "build_tmp"


# ---------------------------------------------------------------------------
# Minimal Pure-Python Standard MIDI File (SMF Type 1) Writer
# ---------------------------------------------------------------------------
def _vlq(val: int) -> bytes:
    val = max(0, int(val))
    out = [val & 0x7F]
    val >>= 7
    while val > 0:
        out.append((val & 0x7F) | 0x80)
        val >>= 7
    return bytes(reversed(out))


class MidiTrack:
    def __init__(self, name: str = ""):
        self.events = []  # (tick, order, bytes)
        if name:
            nb = name.encode("ascii", "ignore")
            self.events.append((0, 0, b"\xFF\x03" + _vlq(len(nb)) + nb))

    def tempo(self, tick: int, bpm: float):
        us = int(round(60_000_000.0 / bpm))
        data = struct.pack(">I", us)[1:]
        self.events.append((tick, 0, b"\xFF\x51\x03" + data))

    def program(self, tick: int, ch: int, prog: int):
        self.events.append((tick, 1, bytes([0xC0 | (ch & 0x0F), prog & 0x7F])))

    def cc(self, tick: int, ch: int, ctrl: int, val: int):
        self.events.append((tick, 2, bytes([0xB0 | (ch & 0x0F), ctrl & 0x7F, max(0, min(127, val))])))

    def note(self, start_tick: int, dur_tick: int, ch: int, pitch: int, vel: int):
        if pitch < 0 or pitch > 127 or vel <= 0:
            return
        vel = max(1, min(127, int(vel)))
        self.events.append((start_tick, 4, bytes([0x90 | (ch & 0x0F), pitch, vel])))
        self.events.append((start_tick + max(1, dur_tick), 3, bytes([0x80 | (ch & 0x0F), pitch, 0])))

    def to_chunk(self) -> bytes:
        self.events.sort(key=lambda e: (e[0], e[1]))
        body = bytearray()
        last_tick = 0
        for tick, _ord, payload in self.events:
            delta = max(0, tick - last_tick)
            body.extend(_vlq(delta))
            body.extend(payload)
            last_tick = tick
        body.extend(b"\x00\xFF\x2F\x00")
        return b"MTrk" + struct.pack(">I", len(body)) + bytes(body)


def write_midi(path: Path, tracks: list, tpq: int = 480):
    hdr = b"MThd" + struct.pack(">IHHH", 6, 1, len(tracks), tpq)
    data = bytearray(hdr)
    for t in tracks:
        data.extend(t.to_chunk())
    path.write_bytes(bytes(data))


# Pitch helpers
NOTE_MAP = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5,
            "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}


def n(name: str) -> int:
    """Convert e.g. 'D4', 'F#5', 'Bb3' to MIDI pitch."""
    if len(name) >= 3 and name[1] in ("#", "b"):
        pc = NOTE_MAP[name[:2]]
        octv = int(name[2:])
    else:
        pc = NOTE_MAP[name[0]]
        octv = int(name[1:])
    return (octv + 1) * 12 + pc


def add_melody(tr: MidiTrack, ch: int, seq: list, start_beat: float, tpq: int = 480,
               vel_base: int = 88, gate: float = 0.92, humanize_seed: int = 1):
    """seq: list of (note_or_None, beats[, vel_mod])."""
    beat = start_beat
    for idx, item in enumerate(seq):
        pitch_spec = item[0]
        dur = float(item[1])
        vmod = item[2] if len(item) > 2 else 0
        if pitch_spec is not None:
            p = n(pitch_spec) if isinstance(pitch_spec, str) else int(pitch_spec)
            # Subtle musical phrasing swell
            swell = int(round(5 * math.sin((idx + humanize_seed) * 0.7)))
            st = int(round(beat * tpq))
            dt = int(round(dur * tpq * gate))
            tr.note(st, dt, ch, p, vel_base + vmod + swell)
        beat += dur
    return beat


def add_arpeggio(tr: MidiTrack, ch: int, chord_notes: list, start_beat: float,
                 beats_len: float, step: float = 0.5, vel: int = 68, tpq: int = 480):
    pitches = [n(x) if isinstance(x, str) else x for x in chord_notes]
    t = 0.0
    i = 0
    while t < beats_len - 1e-6:
        p = pitches[i % len(pitches)]
        accent = 8 if (i % len(pitches) == 0) else (-4 if i % 2 == 1 else 0)
        st = int(round((start_beat + t) * tpq))
        dt = int(round(min(step * 1.35, beats_len - t) * tpq))
        tr.note(st, dt, ch, p, vel + accent)
        t += step
        i += 1


def add_pad_chord(tr: MidiTrack, ch: int, chord_notes: list, start_beat: float,
                  beats_len: float, vel: int = 58, tpq: int = 480):
    st = int(round(start_beat * tpq))
    dt = int(round(beats_len * tpq * 0.98))
    for idx, x in enumerate(chord_notes):
        p = n(x) if isinstance(x, str) else x
        tr.note(st + idx * 8, dt, ch, p, vel - idx * 2)


# ---------------------------------------------------------------------------
# Track 1: title_bellwater — Warm D-Dorian Coastal Folk-Orchestral Title Theme
# ---------------------------------------------------------------------------
def compose_title_bellwater(mid_path: Path):
    tpq = 480
    meta = MidiTrack("Meta")
    meta.tempo(0, 76.0)

    gtr = MidiTrack("Nylon Guitar")
    flute = MidiTrack("Solo Flute")
    strings = MidiTrack("Warm Strings")
    cello = MidiTrack("Cello")
    harp = MidiTrack("Celtic Harp")
    bell = MidiTrack("Harbor Bell")

    # GM Programs: 24 Nylon Guitar, 73 Flute, 48 String Ensemble, 42 Cello, 46 Orchestral Harp, 14 Tubular Bells
    gtr.program(0, 0, 24); gtr.cc(0, 0, 7, 94); gtr.cc(0, 0, 10, 48); gtr.cc(0, 0, 91, 55)
    flute.program(0, 1, 73); flute.cc(0, 1, 7, 102); flute.cc(0, 1, 10, 72); flute.cc(0, 1, 91, 70)
    strings.program(0, 2, 48); strings.cc(0, 2, 7, 74); strings.cc(0, 2, 10, 64); strings.cc(0, 2, 91, 80)
    cello.program(0, 3, 42); cello.cc(0, 3, 7, 86); cello.cc(0, 3, 10, 56); cello.cc(0, 3, 91, 60)
    harp.program(0, 4, 46); harp.cc(0, 4, 7, 78); harp.cc(0, 4, 10, 82); harp.cc(0, 4, 91, 75)
    bell.program(0, 5, 14); bell.cc(0, 5, 7, 68); bell.cc(0, 5, 10, 64); bell.cc(0, 5, 91, 95)

    # 16 bars in 4/4 (64 beats, ~50.5s warm seamless loop)
    # Progression (D Dorian: Dm9 - Cmaj7 - Bbmaj7 - A7sus4 | Dm - F - G - Am7 ...)
    chords = [
        (["D3", "A3", "E4", "F4"], "D2", ["D4", "F4", "A4"]),
        (["C3", "G3", "D4", "E4"], "C2", ["C4", "E4", "G4"]),
        (["Bb2", "F3", "C4", "D4"], "Bb1", ["Bb3", "D4", "F4"]),
        (["A2", "E3", "A3", "C4"], "A1", ["A3", "C4", "E4"]),
        (["D3", "A3", "D4", "F4"], "D2", ["D4", "F4", "A4"]),
        (["F3", "C4", "E4", "A4"], "F2", ["F4", "A4", "C5"]),
        (["G3", "B3", "D4", "G4"], "G2", ["G4", "B4", "D5"]),
        (["A2", "E3", "G3", "C4"], "A1", ["A3", "E4", "G4"]),
        # Section B (lifted coastal sunrise)
        (["Bb2", "F3", "A3", "D4"], "Bb1", ["D4", "F4", "Bb4"]),
        (["C3", "G3", "C4", "E4"], "C2", ["E4", "G4", "C5"]),
        (["D3", "A3", "E4", "F4"], "D2", ["F4", "A4", "D5"]),
        (["F3", "C4", "G4", "A4"], "F2", ["A4", "C5", "F5"]),
        (["G3", "B3", "D4", "F4"], "G2", ["G4", "B4", "D5"]),
        (["C3", "G3", "D4", "E4"], "C2", ["E4", "G4", "C5"]),
        (["Bb2", "F3", "A3", "D4"], "Bb1", ["D4", "F4", "A4"]),
        (["A2", "E3", "A3", "C#4"], "A1", ["C#4", "E4", "A4"]),
    ]

    for bar, (arp, bass, pad) in enumerate(chords):
        b = bar * 4.0
        add_arpeggio(gtr, 0, arp + list(reversed(arp[1:-1])), b, 4.0, step=0.5, vel=66, tpq=tpq)
        cello.note(int(b * tpq), int(3.85 * tpq), 3, n(bass) + 12, 74 if bar < 8 else 82)
        if bar >= 4:
            add_pad_chord(strings, 2, pad, b, 4.0, vel=52 if bar < 8 else 64, tpq=tpq)
        if bar in (0, 4, 8, 12):
            add_arpeggio(harp, 4, pad + [pad[0][:-1] + str(int(pad[0][-1]) + 1)], b, 2.0, step=0.25, vel=60, tpq=tpq)
        if bar in (0, 8):
            bell.note(int(b * tpq), int(3.5 * tpq), 5, n("D5") if bar == 0 else n("A5"), 62)

    # Lyrical solo flute theme (enters bar 2, breathes gently)
    flute_seq = [
        (None, 4.0),
        ("A4", 1.5, -4), ("D5", 0.5, 2), ("E5", 1.0, 4), ("F5", 1.0, 6),
        ("E5", 1.5, 2), ("C5", 0.5, -2), ("D5", 2.0, 0),
        ("A4", 1.0, -4), ("C5", 1.0, 0), ("D5", 1.5, 4), ("C5", 0.5, -2),
        ("A4", 3.0, -6), (None, 1.0),
        # Phrase 2
        ("D5", 1.0, 2), ("E5", 0.5, 4), ("F5", 1.5, 8), ("G5", 1.0, 10),
        ("A5", 1.5, 10), ("G5", 0.5, 6), ("F5", 1.0, 4), ("E5", 1.0, 2),
        ("D5", 1.5, 4), ("B4", 0.5, 0), ("C5", 1.0, 2), ("D5", 1.0, 4),
        ("E5", 3.0, 0), (None, 1.0),
        # Section B (emotional swell)
        ("F5", 1.5, 8), ("G5", 0.5, 10), ("A5", 1.5, 12), ("F5", 0.5, 6),
        ("G5", 1.5, 8), ("E5", 0.5, 4), ("C5", 2.0, 2),
        ("D5", 1.0, 4), ("F5", 1.0, 8), ("A5", 1.5, 12), ("G5", 0.5, 8),
        ("F5", 2.0, 6), ("E5", 1.0, 4), ("D5", 1.0, 2),
        ("G5", 1.5, 8), ("F5", 0.5, 6), ("E5", 1.0, 4), ("D5", 1.0, 2),
        ("E5", 1.5, 4), ("C5", 0.5, 0), ("G4", 2.0, -4),
        ("A4", 1.0, -2), ("D5", 1.0, 4), ("F5", 1.0, 6), ("E5", 1.0, 4),
        ("D5", 3.0, 0), (None, 1.0),
    ]
    add_melody(flute, 1, flute_seq, 0.0, tpq=tpq, vel_base=84, gate=0.94, humanize_seed=3)
    write_midi(mid_path, [meta, gtr, flute, strings, cello, harp, bell], tpq=tpq)


# ---------------------------------------------------------------------------
# Track 2: oakhaven_pier — Sunlit Adriatic Harbor Town Waltz / 6-8 Promenade
# ---------------------------------------------------------------------------
def compose_oakhaven_pier(mid_path: Path):
    tpq = 480
    meta = MidiTrack("Meta")
    meta.tempo(0, 108.0)  # Lilting 3/4 coastal harbor feel

    gtr = MidiTrack("Acoustic Guitar")
    acc = MidiTrack("Accordion")
    flute = MidiTrack("Flute")
    oboe = MidiTrack("Oboe")
    pizz = MidiTrack("Pizzicato Bass")
    perc = MidiTrack("Light Percussion")

    gtr.program(0, 0, 24); gtr.cc(0, 0, 7, 90); gtr.cc(0, 0, 10, 42); gtr.cc(0, 0, 91, 45)
    acc.program(0, 1, 21); acc.cc(0, 1, 7, 72); acc.cc(0, 1, 10, 82); acc.cc(0, 1, 91, 50)
    flute.program(0, 2, 73); flute.cc(0, 2, 7, 98); flute.cc(0, 2, 10, 60); flute.cc(0, 2, 91, 60)
    oboe.program(0, 3, 68); oboe.cc(0, 3, 7, 84); oboe.cc(0, 3, 10, 74); oboe.cc(0, 3, 91, 55)
    pizz.program(0, 4, 45); pizz.cc(0, 4, 7, 86); pizz.cc(0, 4, 10, 56); pizz.cc(0, 4, 91, 35)
    perc.cc(0, 9, 7, 56); perc.cc(0, 9, 91, 40)

    # 24 bars of 3/4 (72 beats, ~40s warm sunny town loop in G Major / E Minor)
    prog = [
        ("G2", ["G3", "B3", "D4"]), ("D2", ["F#3", "A3", "D4"]),
        ("E2", ["G3", "B3", "E4"]), ("B2", ["F#3", "B3", "D4"]),
        ("C3", ["G3", "C4", "E4"]), ("G2", ["G3", "B3", "D4"]),
        ("A2", ["A3", "C4", "E4"]), ("D2", ["F#3", "A3", "D4"]),
        # Repeat with warm cadence
        ("G2", ["G3", "B3", "D4"]), ("B2", ["F#3", "B3", "D4"]),
        ("C3", ["G3", "C4", "E4"]), ("G2", ["G3", "B3", "D4"]),
        ("A2", ["A3", "C4", "E4"]), ("D2", ["F#3", "A3", "C4"]),
        ("G2", ["G3", "B3", "D4"]), ("G2", ["G3", "B3", "D4"]),
        # B section (sunny breeze on the pier)
        ("E2", ["G3", "B3", "E4"]), ("C3", ["G3", "C4", "E4"]),
        ("G2", ["G3", "B3", "D4"]), ("D2", ["F#3", "A3", "D4"]),
        ("E2", ["G3", "B3", "E4"]), ("A2", ["A3", "C4", "E4"]),
        ("C3", ["G3", "C4", "E4"]), ("D2", ["F#3", "A3", "D4"]),
    ]

    for bar, (bass, triad) in enumerate(prog):
        b = bar * 3.0
        # Classic coastal waltz guitar: bass on 1, strummed triad on 2 & 3
        gtr.note(int(b * tpq), int(0.95 * tpq), 0, n(bass) + 12, 78)
        for beat_off in (1.0, 2.0):
            for idx, note_s in enumerate(triad):
                gtr.note(int((b + beat_off) * tpq) + idx * 14, int(0.75 * tpq), 0, n(note_s), 64 if beat_off == 1.0 else 56)
        # Pizzicato bass on beat 1 and gentle pickup on beat 3
        pizz.note(int(b * tpq), int(0.8 * tpq), 4, n(bass) + 12, 82)
        if bar % 2 == 1:
            pizz.note(int((b + 2.5) * tpq), int(0.4 * tpq), 4, n(triad[0]), 60)
        # Warm accordion chord swell on bars 8..23
        if bar >= 8:
            add_pad_chord(acc, 1, triad, b, 2.8, vel=48 if bar < 16 else 56, tpq=tpq)
        # Subtle coastal tambourine / shaker (GM 54 tambourine, 70 maracas)
        perc.note(int(b * tpq), 120, 9, 54, 42)
        perc.note(int((b + 1.0) * tpq), 100, 9, 70, 32)
        perc.note(int((b + 2.0) * tpq), 100, 9, 70, 38)

    # Flute leads bars 0-15, Oboe answers bars 8-15 & 16-23
    flute_seq = [
        ("B4", 1.0, 0), ("D5", 1.5, 6), ("G5", 0.5, 8),
        ("F#5", 1.5, 4), ("E5", 0.5, 2), ("D5", 1.0, 0),
        ("E5", 1.5, 4), ("D5", 0.5, 0), ("B4", 1.0, -2),
        ("D5", 2.0, 2), (None, 1.0),
        ("E5", 1.0, 4), ("G5", 1.0, 8), ("F#5", 0.5, 4), ("E5", 0.5, 2),
        ("D5", 1.5, 2), ("B4", 0.5, -2), ("G4", 1.0, -4),
        ("A4", 1.0, -2), ("C5", 1.0, 2), ("B4", 1.0, 0),
        ("A4", 2.0, -2), (None, 1.0),
        # Second 8 bars (joyful lift)
        ("B4", 1.0, 2), ("D5", 1.0, 6), ("G5", 1.0, 10),
        ("F#5", 1.5, 6), ("D5", 0.5, 2), ("B4", 1.0, 0),
        ("C5", 1.0, 2), ("E5", 1.5, 8), ("G5", 0.5, 10),
        ("D5", 2.0, 4), ("B4", 1.0, 0),
        ("C5", 1.0, 2), ("A4", 1.0, 0), ("B4", 0.5, 2), ("C5", 0.5, 4),
        ("D5", 1.5, 6), ("C5", 0.5, 2), ("A4", 1.0, 0),
        ("G4", 2.5, 0), (None, 0.5), (None, 3.0),
        # B section high filigree
        (None, 3.0), (None, 3.0),
        ("B5", 1.0, 4), ("A5", 1.0, 2), ("G5", 1.0, 0),
        ("F#5", 2.0, 0), (None, 1.0),
        ("G5", 1.0, 4), ("F#5", 0.5, 2), ("E5", 0.5, 0), ("D5", 1.0, 0),
        ("E5", 1.5, 4), ("D5", 0.5, 0), ("C5", 1.0, 0),
        ("E5", 1.0, 4), ("G5", 1.0, 8), ("F#5", 1.0, 6),
        ("D5", 2.0, 4), (None, 1.0),
    ]
    oboe_seq = [
        (None, 48.0),  # enters at bar 16 (B section)
        ("G4", 1.0, 0), ("B4", 1.5, 4), ("E5", 0.5, 6),
        ("E5", 1.5, 6), ("D5", 0.5, 2), ("C5", 1.0, 0),
        ("D5", 1.5, 4), ("C5", 0.5, 0), ("B4", 1.0, -2),
        ("A4", 2.0, -2), (None, 1.0),
        ("B4", 1.0, 2), ("E5", 1.0, 6), ("D5", 1.0, 4),
        ("C5", 1.5, 2), ("B4", 0.5, 0), ("A4", 1.0, -2),
        ("G4", 1.0, -2), ("C5", 1.0, 4), ("E5", 1.0, 6),
        ("D5", 2.0, 2), (None, 1.0),
    ]
    add_melody(flute, 2, flute_seq, 0.0, tpq=tpq, vel_base=84, gate=0.90, humanize_seed=5)
    add_melody(oboe, 3, oboe_seq, 0.0, tpq=tpq, vel_base=80, gate=0.92, humanize_seed=7)
    write_midi(mid_path, [meta, gtr, acc, flute, oboe, pizz, perc], tpq=tpq)


# ---------------------------------------------------------------------------
# Track 3: battle_brine — Melodic Suikoden-Spirited Tactical Battle Theme
# ---------------------------------------------------------------------------
def compose_battle_brine(mid_path: Path):
    tpq = 480
    meta = MidiTrack("Meta")
    meta.tempo(0, 146.0)

    strings = MidiTrack("Marcato Strings")
    lead_fl = MidiTrack("Lead Flute/Violin")
    brass = MidiTrack("French Horn")
    bass = MidiTrack("Cello/Bass")
    timp = MidiTrack("Timpani")
    drums = MidiTrack("Percussion")

    strings.program(0, 0, 48); strings.cc(0, 0, 7, 86); strings.cc(0, 0, 10, 48); strings.cc(0, 0, 91, 45)
    lead_fl.program(0, 1, 40); lead_fl.cc(0, 1, 7, 104); lead_fl.cc(0, 1, 10, 68); lead_fl.cc(0, 1, 91, 55)  # Solo Violin
    brass.program(0, 2, 60); brass.cc(0, 2, 7, 88); brass.cc(0, 2, 10, 76); brass.cc(0, 2, 91, 55)  # French Horn
    bass.program(0, 3, 43); bass.cc(0, 3, 7, 94); bass.cc(0, 3, 10, 56); bass.cc(0, 3, 91, 35)  # Contrabass
    timp.program(0, 4, 47); timp.cc(0, 4, 7, 96); timp.cc(0, 4, 10, 64); timp.cc(0, 4, 91, 50)  # Timpani
    drums.cc(0, 9, 7, 84); drums.cc(0, 9, 91, 40)

    # 32 bars in 4/4 (128 beats at 146 BPM, ~52.6s rich loopable battle energy: A -> B -> A' -> C bridge)
    bars = [
        ("E2", ["E3", "B3", "E4"]), ("E2", ["E3", "B3", "G4"]),
        ("C2", ["C3", "G3", "E4"]), ("D2", ["D3", "A3", "F#4"]),
        ("E2", ["E3", "B3", "E4"]), ("G2", ["G3", "D4", "B4"]),
        ("A2", ["A3", "E4", "C5"]), ("B2", ["B3", "F#4", "D#5"]),
        # Section B (heroic brass lift)
        ("C2", ["C3", "G3", "E4"]), ("D2", ["D3", "A3", "F#4"]),
        ("G2", ["G3", "D4", "B4"]), ("E2", ["E3", "B3", "G4"]),
        ("A2", ["A3", "E4", "C5"]), ("B2", ["B3", "F#4", "D#5"]),
        ("C2", ["C3", "G3", "E4"]), ("B2", ["B3", "F#4", "D#5"]),
        # Section A' (intensified variation)
        ("E2", ["E3", "B3", "E4"]), ("G2", ["G3", "D4", "B4"]),
        ("C2", ["C3", "G3", "E4"]), ("D2", ["D3", "A3", "F#4"]),
        ("E2", ["E3", "B3", "E4"]), ("A2", ["A3", "E4", "C5"]),
        ("G2", ["G3", "D4", "B4"]), ("B2", ["B3", "F#4", "D#5"]),
        # Section C (dramatic coastal modulation bridge back to E minor)
        ("A2", ["A3", "E4", "C5"]), ("G2", ["G3", "D4", "B4"]),
        ("F#2", ["F#3", "C4", "A4"]), ("B2", ["B3", "F#4", "D#5"]),
        ("C2", ["C3", "G3", "E4"]), ("D2", ["D3", "A3", "F#4"]),
        ("E2", ["E3", "B3", "G4"]), ("B2", ["B3", "F#4", "D#5"]),
    ]

    for bar, (bnote, chord) in enumerate(bars):
        b = bar * 4.0
        # Driving 8th-note string & bass ostinato
        for step in range(8):
            t = b + step * 0.5
            vel = 88 if step in (0, 3, 6) else 66
            bass.note(int(t * tpq), int(0.38 * tpq), 3, n(bnote) + 12, vel)
            c_note = chord[step % len(chord)]
            strings.note(int(t * tpq), int(0.35 * tpq), 0, n(c_note), vel - 6)
        # Timpani accents
        timp.note(int(b * tpq), int(0.6 * tpq), 4, n(bnote) + 12, 96)
        timp.note(int((b + 2.5) * tpq), int(0.45 * tpq), 4, n(bnote) + 12, 78)
        # Crisp martial snare + kick + hi-hat (GM 36 kick, 38 snare, 42 closed hh, 49 crash)
        for step in range(8):
            t = int((b + step * 0.5) * tpq)
            if step in (0, 4, 5):
                drums.note(t, 120, 9, 36, 92 if step == 0 else 76)
            if step in (2, 6):
                drums.note(t, 120, 9, 38, 86)
            if step == 7 and bar % 4 == 3:
                drums.note(t, 100, 9, 38, 78)
            drums.note(t, 80, 9, 42, 54 if step % 2 == 0 else 40)
        if bar in (0, 8):
            drums.note(int(b * tpq), 300, 9, 49, 86)

    # Soaring Violin lead melody
    violin_seq = [
        ("E5", 0.5, 6), ("G5", 0.5, 8), ("B5", 1.0, 12), ("A5", 0.5, 6), ("G5", 0.5, 4), ("F#5", 1.0, 4),
        ("G5", 1.0, 8), ("E5", 0.5, 2), ("B4", 0.5, 0), ("E5", 1.5, 6), ("F#5", 0.5, 4),
        ("G5", 1.0, 8), ("E5", 0.5, 4), ("C5", 0.5, 0), ("G5", 1.0, 8), ("F#5", 1.0, 6),
        ("D5", 1.5, 4), ("E5", 0.5, 4), ("F#5", 2.0, 8),
        ("E5", 0.5, 6), ("G5", 0.5, 8), ("B5", 1.0, 12), ("C6", 0.5, 14), ("B5", 0.5, 10), ("A5", 1.0, 8),
        ("B5", 1.5, 12), ("G5", 0.5, 8), ("D5", 1.0, 4), ("G5", 1.0, 8),
        ("A5", 1.0, 10), ("G5", 0.5, 6), ("F#5", 0.5, 4), ("E5", 1.0, 4), ("C5", 1.0, 2),
        ("B4", 1.0, 4), ("D#5", 1.0, 8), ("F#5", 1.5, 10), ("A5", 0.5, 10),
        # Section B (heroic lift)
        ("G5", 1.5, 12), ("E5", 0.5, 8), ("C5", 1.0, 6), ("E5", 1.0, 8),
        ("F#5", 1.5, 10), ("D5", 0.5, 6), ("A4", 1.0, 4), ("D5", 1.0, 8),
        ("G5", 1.0, 12), ("A5", 0.5, 12), ("B5", 1.5, 14), ("A5", 1.0, 10),
        ("G5", 1.5, 10), ("F#5", 0.5, 6), ("E5", 2.0, 8),
        ("A5", 1.0, 12), ("B5", 0.5, 12), ("C6", 1.5, 14), ("B5", 1.0, 12),
        ("F#5", 1.5, 10), ("G5", 0.5, 10), ("A5", 1.0, 12), ("F#5", 1.0, 8),
        ("E5", 1.0, 10), ("G5", 1.0, 12), ("C6", 1.5, 14), ("A5", 0.5, 10),
        ("B5", 2.5, 14), (None, 1.5),
    ]
    horn_seq = [
        (None, 32.0),  # Enters bold in Section B
        ("C4", 2.0, 4), ("E4", 2.0, 6),
        ("D4", 2.0, 4), ("F#4", 2.0, 8),
        ("G4", 2.0, 10), ("B4", 2.0, 12),
        ("G4", 2.0, 8), ("E4", 2.0, 6),
        ("A4", 2.0, 10), ("E4", 2.0, 6),
        ("F#4", 2.0, 8), ("B4", 2.0, 12),
        ("G4", 2.0, 10), ("E4", 2.0, 8),
        ("F#4", 3.0, 12), (None, 1.0),
    ]
    add_melody(lead_fl, 1, violin_seq, 0.0, tpq=tpq, vel_base=90, gate=0.88, humanize_seed=11)
    add_melody(lead_fl, 1, violin_seq, 64.0, tpq=tpq, vel_base=94, gate=0.90, humanize_seed=19)
    add_melody(horn_seq_tr := brass, 2, horn_seq, 0.0, tpq=tpq, vel_base=86, gate=0.92, humanize_seed=13)
    add_melody(horn_seq_tr, 2, horn_seq, 64.0, tpq=tpq, vel_base=92, gate=0.92, humanize_seed=23)
    write_midi(mid_path, [meta, strings, lead_fl, brass, bass, timp, drums], tpq=tpq)


def _fold_loop_tail(wav_in: Path, wav_out: Path, loop_sec: float):
    """Fold reverb/ring tail cleanly back into the beginning of the loop for seamless zero-gap playback."""
    import numpy as np
    with wave.open(str(wav_in), "rb") as w:
        sr = w.getframerate()
        ch = w.getnchannels()
        raw = w.readframes(w.getnframes())
    samples = np.frombuffer(raw, dtype=np.int16).astype(np.float32).reshape(-1, ch)
    loop_frames = min(len(samples), int(round(loop_sec * sr)))
    body = samples[:loop_frames].copy()
    tail = samples[loop_frames:]
    if len(tail) > 0:
        n_fold = min(len(tail), loop_frames)
        # Gentle exponential fade on folded tail
        fade = np.linspace(1.0, 0.0, n_fold, dtype=np.float32)[:, None]
        body[:n_fold] += tail[:n_fold] * fade * 0.85
    peak = float(np.max(np.abs(body))) + 1e-6
    if peak > 30500.0:
        body *= (30500.0 / peak)
    pcm = np.clip(body, -32767, 32767).astype(np.int16)
    with wave.open(str(wav_out), "wb") as w:
        w.setnchannels(ch)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(pcm.tobytes())


def render_track(name: str, composer_fn, reverb_wet: str = "0.28", loop_sec: float = 0.0):
    TMP_DIR.mkdir(parents=True, exist_ok=True)
    MUSIC_DIR.mkdir(parents=True, exist_ok=True)
    mid_p = TMP_DIR / f"{name}.mid"
    wav_p = TMP_DIR / f"{name}.wav"
    wav_rev = TMP_DIR / f"{name}_rev.wav"
    wav_loop = TMP_DIR / f"{name}_loop.wav"
    ogg_p = MUSIC_DIR / f"{name}.ogg"
    composer_fn(mid_p)
    subprocess.run([str(MIDI2WAV), str(SF2_PATH), str(mid_p), str(wav_p), "1.8"], check=True)
    # Apply warm hall reverb first, THEN fold tail into start for truly seamless OGG looping!
    af_rev = f"aecho=0.85:0.78:42|74:{reverb_wet}|0.16,equalizer=f=220:t=q:w=1.2:g=1.5"
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", str(wav_p), "-af", af_rev, str(wav_rev)], check=True)
    src_for_ogg = wav_rev
    if loop_sec > 0.0:
        _fold_loop_tail(wav_rev, wav_loop, loop_sec)
        src_for_ogg = wav_loop
    subprocess.run([
        "ffmpeg", "-y", "-v", "error", "-i", str(src_for_ogg),
        "-af", "loudnorm=I=-16:TP=-1.5:LRA=11", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "5", str(ogg_p)
    ], check=True)
    print(f"MUSIC_OK: {ogg_p.relative_to(ROOT)} ({ogg_p.stat().st_size // 1024} KB)")


# ---------------------------------------------------------------------------
# Tactile Foley & Instrument SFX (rendered via SoundFont + filtered noise/body)
# ---------------------------------------------------------------------------
def render_sf2_sfx(name: str, program: int, channel: int, notes: list, tail: float = 0.6, af: str = ""):
    TMP_DIR.mkdir(parents=True, exist_ok=True)
    SFX_DIR.mkdir(parents=True, exist_ok=True)
    mid_p = TMP_DIR / f"sfx_{name}.mid"
    wav_p = TMP_DIR / f"sfx_{name}.wav"
    ogg_p = SFX_DIR / f"{name}.ogg"
    tpq = 480
    meta = MidiTrack("Meta"); meta.tempo(0, 120.0)
    tr = MidiTrack(name)
    if channel != 9:
        tr.program(0, channel, program)
    tr.cc(0, channel, 7, 118)
    for start_s, dur_s, pitch, vel in notes:
        tr.note(int(start_s * 2 * tpq), int(dur_s * 2 * tpq), channel, pitch, vel)
    write_midi(mid_p, [meta, tr], tpq=tpq)
    subprocess.run([str(MIDI2WAV), str(SF2_PATH), str(mid_p), str(wav_p), str(tail)], check=True)
    cmd = ["ffmpeg", "-y", "-v", "error", "-i", str(wav_p)]
    if af:
        cmd += ["-af", af]
    cmd += ["-c:a", "libvorbis", "-q:a", "4", str(ogg_p)]
    subprocess.run(cmd, check=True)
    print(f"SFX_OK:   {ogg_p.relative_to(ROOT)} ({ogg_p.stat().st_size // 1024} KB)")


def build_all_sfx():
    # Crisp woodblock UI ticks (GM 115 Woodblock)
    render_sf2_sfx("ui_move", 115, 0, [(0.0, 0.06, 74, 86)], tail=0.18, af="highpass=f=240,volume=0.8")
    render_sf2_sfx("ui_confirm", 46, 0, [(0.0, 0.14, n("D5"), 94), (0.06, 0.22, n("A5"), 102)], tail=0.35, af="aecho=0.8:0.7:28:0.25")
    render_sf2_sfx("ui_cancel", 115, 0, [(0.0, 0.07, 66, 86), (0.05, 0.09, 61, 74)], tail=0.22)
    # Bronze harbor bell toll (GM 14 Tubular Bells)
    render_sf2_sfx("bell_toll", 14, 0, [(0.0, 1.8, n("D4"), 108), (0.02, 1.6, n("A4"), 72)], tail=1.2, af="aecho=0.85:0.8:65|110:0.35|0.2")
    # Combat impacts via GM percussion & brass/harp stings
    render_sf2_sfx("hit_slash", 0, 9, [(0.0, 0.08, 38, 118), (0.02, 0.10, 49, 90)], tail=0.25, af="highpass=f=450,volume=1.1")
    render_sf2_sfx("hit_heavy", 47, 0, [(0.0, 0.25, n("D2") + 12, 124), (0.01, 0.18, n("A1") + 12, 112)], tail=0.45, af="lowpass=f=900,volume=1.2")
    render_sf2_sfx("seal_cast", 46, 0, [
        (0.00, 0.20, n("D5"), 92), (0.06, 0.22, n("F5"), 96),
        (0.12, 0.25, n("A5"), 102), (0.18, 0.35, n("D6"), 108)
    ], tail=0.55, af="aecho=0.85:0.75:45|90:0.35|0.2")
    render_sf2_sfx("heal_chime", 9, 0, [
        (0.00, 0.25, n("G5"), 90), (0.09, 0.25, n("B5"), 94), (0.18, 0.45, n("D6"), 100)
    ], tail=0.55, af="aecho=0.85:0.8:50:0.3")
    render_sf2_sfx("pair_art", 60, 0, [
        (0.00, 0.18, n("D4"), 108), (0.10, 0.18, n("A4"), 114), (0.20, 0.45, n("D5"), 122)
    ], tail=0.6, af="aecho=0.85:0.75:40|80:0.3|0.18")
    render_sf2_sfx("footstep_stone", 115, 0, [(0.0, 0.04, 52, 54)], tail=0.10, af="lowpass=f=650,volume=0.55")


def main():
    if not MIDI2WAV.exists():
        print("ERROR: tools/audio/midi2wav missing; compile midi2wav.c first!", file=sys.stderr)
        sys.exit(1)
    if not SF2_PATH.exists():
        print("ERROR: tools/audio/TimGM6mb.sf2 missing!", file=sys.stderr)
        sys.exit(1)
    render_track("title_bellwater", compose_title_bellwater, reverb_wet="0.32", loop_sec=64.0 * 60.0 / 76.0)
    render_track("oakhaven_pier", compose_oakhaven_pier, reverb_wet="0.24", loop_sec=72.0 * 60.0 / 108.0)
    render_track("battle_brine", compose_battle_brine, reverb_wet="0.22", loop_sec=128.0 * 60.0 / 146.0)
    build_all_sfx()


if __name__ == "__main__":
    main()
