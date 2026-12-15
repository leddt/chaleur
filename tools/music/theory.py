"""Pitch helpers: note names, scales, scale degrees, chords and progressions.

Notes are MIDI numbers (floats allowed for microtones). Names use sharps or
flats and an octave: "A4" = 69, "C#3", "Bb2". Middle C is C4 = 60.
"""
from __future__ import annotations

import re

_PC = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
_NOTE_RE = re.compile(r"^([A-Ga-g])([#b]*)(-?\d+)$")

SCALES = {
    "major": (0, 2, 4, 5, 7, 9, 11),
    "minor": (0, 2, 3, 5, 7, 8, 10),          # natural minor / aeolian
    "harmonic_minor": (0, 2, 3, 5, 7, 8, 11),
    "dorian": (0, 2, 3, 5, 7, 9, 10),
    "mixolydian": (0, 2, 4, 5, 7, 9, 10),
    "lydian": (0, 2, 4, 6, 7, 9, 11),
    "phrygian": (0, 1, 3, 5, 7, 8, 10),
    "major_pent": (0, 2, 4, 7, 9),
    "minor_pent": (0, 3, 5, 7, 10),
    "blues": (0, 3, 5, 6, 7, 10),
}

CHORDS = {
    "": (0, 4, 7), "maj": (0, 4, 7), "m": (0, 3, 7), "dim": (0, 3, 6), "aug": (0, 4, 8),
    "sus2": (0, 2, 7), "sus4": (0, 5, 7), "5": (0, 7),
    "7": (0, 4, 7, 10), "maj7": (0, 4, 7, 11), "m7": (0, 3, 7, 10), "m7b5": (0, 3, 6, 10),
    "6": (0, 4, 7, 9), "m6": (0, 3, 7, 9), "add9": (0, 4, 7, 14), "madd9": (0, 3, 7, 14),
    "9": (0, 4, 7, 10, 14), "m9": (0, 3, 7, 10, 14), "maj9": (0, 4, 7, 11, 14),
}


def note(name) -> float:
    """'A4' -> 69. Ints/floats pass through unchanged."""
    if isinstance(name, (int, float)):
        return float(name)
    m = _NOTE_RE.match(name.strip())
    if not m:
        raise ValueError("bad note name: %r" % name)
    letter, acc, octave = m.groups()
    pc = _PC[letter.upper()] + acc.count("#") - acc.count("b")
    return float(12 * (int(octave) + 1) + pc)


def hz(n) -> float:
    """MIDI note (or name) -> Hz, A4 = 440."""
    return 440.0 * 2.0 ** ((note(n) - 69.0) / 12.0)


class Key:
    """A tonic + scale. `degree(d)` maps 1-based scale degrees to MIDI notes.

    Degrees past the scale length climb octaves (8 = tonic up an octave in a
    7-note scale), 0 and negatives go down (0 = degree 7 below). Fractional
    accidentals: degree("b3") or degree(3, alter=-1).
    """

    def __init__(self, tonic: str = "A3", scale: str = "minor"):
        self.tonic = note(tonic)
        self.scale_name = scale
        self.steps = SCALES[scale]

    def degree(self, d, alter: int = 0, octave: int = 0) -> float:
        if isinstance(d, str):
            alter += d.count("#") - d.count("b")
            d = int(d.strip("#b"))
        n = len(self.steps)
        idx = d - 1
        octs, pos = divmod(idx, n)
        return self.tonic + 12 * (octs + octave) + self.steps[pos] + alter

    def degrees(self, ds, octave: int = 0) -> list[float]:
        return [self.degree(d, octave=octave) for d in ds]

    def triad(self, d, size: int = 3, octave: int = 0) -> list[float]:
        """Diatonic chord stacked in thirds on degree d (size 3 = triad, 4 = seventh)."""
        return [self.degree(d + 2 * i, octave=octave) for i in range(size)]

    def contains(self, midi: float) -> bool:
        return (int(round(midi - self.tonic)) % 12) in self.steps


def chord(symbol: str, octave: int = 3) -> list[float]:
    """Chord symbol -> MIDI notes, root in `octave`. 'Am7', 'F', 'G/B' (slash bass
    one octave below), 'Csus4', 'E7'."""
    bass = None
    if "/" in symbol:
        symbol, bass = symbol.split("/")
    m = re.match(r"^([A-G][#b]?)(.*)$", symbol)
    if not m:
        raise ValueError("bad chord: %r" % symbol)
    root = note(m.group(1) + str(octave))
    notes = [root + i for i in CHORDS[m.group(2)]]
    if bass:
        b = note(bass + str(octave))
        while b >= notes[0]:
            b -= 12
        notes = [b] + notes
    return notes


def voice_lead(chords: list[list[float]], center: float = 60.0) -> list[list[float]]:
    """Close voicing of each chord around a drifting centre (the previous chord's mean),
    so consecutive chords move by small steps. Good for pads and comping."""
    out = []
    c = center
    for ch in chords:
        voiced = sorted({pc + 12 * round((c - pc) / 12) for pc in (n % 12 for n in ch)})
        out.append(voiced)
        c = 0.5 * center + 0.5 * (sum(voiced) / len(voiced))
    return out


def progression(key: Key, degrees: list, size: int = 3, octave: int = 0) -> list[list[float]]:
    """Diatonic progression from degrees, e.g. progression(Key('A3'), [1, 6, 3, 7])."""
    return [key.triad(d, size, octave) for d in degrees]


def arpeggiate(ch: list[float], pattern: str = "up", octaves: int = 1) -> list[float]:
    """Note order for an arpeggio: up, down, updown, or index string like '0121'."""
    notes = [n + 12 * o for o in range(octaves) for n in sorted(ch)]
    if pattern == "up":
        return notes
    if pattern == "down":
        return notes[::-1]
    if pattern == "updown":
        return notes + notes[-2:0:-1]
    return [notes[int(c) % len(notes)] for c in pattern]
