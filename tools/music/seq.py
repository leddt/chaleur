"""Sequencing: tempo grid, notes, parts, step patterns, melodies, chords, swing,
humanization, sections and automation curves.

Time is counted in BEATS (quarter notes at `bpm`) from the loop start. A Part is
a list of Note; every transform returns a new Part (parts are cheap, copy freely).
Notes may start before 0 or end after the loop: the renderers wrap them around
the loop, so pickups and tails land where they would in an endless playback.
"""
from __future__ import annotations

import math
import zlib
from dataclasses import dataclass, field, replace

import numpy as np

from recur import SR
from theory import Key, chord, note as note_num, voice_lead, arpeggiate


# ---------------------------------------------------------------- time grid

@dataclass(frozen=True)
class Grid:
    bpm: float
    beats_per_bar: int = 4

    @property
    def beat_s(self) -> float:
        return 60.0 / self.bpm

    @property
    def bar_s(self) -> float:
        return self.beat_s * self.beats_per_bar

    def bars(self, n: float) -> float:
        """Bars -> beats."""
        return n * self.beats_per_bar

    def sec(self, beats: float) -> float:
        return beats * self.beat_s

    def smp(self, beats: float) -> int:
        """Beats -> sample index (rounded)."""
        return int(round(beats * self.beat_s * SR))

    def pos(self, bar: float, beat: float = 0.0) -> float:
        """0-based bar + beat -> beats."""
        return bar * self.beats_per_bar + beat


def rng_for(*keys) -> np.random.Generator:
    """Deterministic generator from any mix of ints and strings (str hashed with crc32,
    never Python's randomized hash())."""
    ints = [k if isinstance(k, int) else zlib.crc32(str(k).encode()) for k in keys]
    return np.random.default_rng(ints)


# ---------------------------------------------------------------- notes / parts

@dataclass
class Note:
    start: float            # beats
    dur: float              # beats (gate length)
    pitch: float            # MIDI number (drums: GM drum key)
    vel: float = 0.8        # 0..1
    p: dict = field(default_factory=dict)   # per-note params (pan, glide, cut, any voice option)

    @property
    def end(self) -> float:
        return self.start + self.dur


class Part(list):
    """A list of Note with chainable, non-mutating transforms."""

    def _map(self, fn) -> "Part":
        return Part(fn(replace(n, p=dict(n.p))) for n in self)

    def __add__(self, other) -> "Part":
        return Part(list.__add__(self, other))

    def sorted(self) -> "Part":
        return Part(sorted(self, key=lambda n: (n.start, n.pitch)))

    def shift(self, beats: float) -> "Part":
        return self._map(lambda n: replace(n, start=n.start + beats))

    def transpose(self, semis: float) -> "Part":
        return self._map(lambda n: replace(n, pitch=n.pitch + semis))

    def repeat(self, times: int, period: float) -> "Part":
        """`times` copies, each `period` beats later than the previous."""
        out = Part()
        for i in range(times):
            out += self.shift(i * period)
        return out

    def vel(self, scale: float = 1.0, add: float = 0.0) -> "Part":
        return self._map(lambda n: replace(n, vel=float(np.clip(n.vel * scale + add, 0.01, 1.0))))

    def stretch(self, k: float) -> "Part":
        """Scales starts and durations (k=0.5 = double time)."""
        return self._map(lambda n: replace(n, start=n.start * k, dur=n.dur * k))

    def gate(self, k: float) -> "Part":
        """Scales durations only (k<1 staccato, k>1 legato overlap)."""
        return self._map(lambda n: replace(n, dur=n.dur * k))

    def legato(self, overlap: float = 0.0) -> "Part":
        """Extends each note to the next note's start (+ overlap beats). Monophonic lines."""
        s = self.sorted()
        for a, b in zip(s, s[1:]):
            if b.start > a.start:
                a.dur = b.start - a.start + overlap
        return s

    def with_p(self, **params) -> "Part":
        """Sets per-note params on every note, e.g. .with_p(pan=-0.3)."""
        return self._map(lambda n: (n.p.update(params), n)[1])

    def where(self, pred) -> "Part":
        return Part(n for n in self if pred(n))

    def window(self, start: float, end: float) -> "Part":
        """Notes starting in [start, end)."""
        return self.where(lambda n: start <= n.start < end)

    def swing(self, amount: float, unit: float = 0.25) -> "Part":
        """Delays every off-beat `unit` (0.25 = 16ths, 0.5 = 8ths). amount 0 = straight,
        1 = full triplet feel (off-beat at 2/3 of the pair). Positions in between are
        warped linearly, so durations follow."""
        def warp(t: float) -> float:
            pair = 2 * unit
            base = math.floor(t / pair) * pair
            x = t - base
            mid = unit * (1 + amount / 3.0)
            y = x * mid / unit if x < unit else mid + (x - unit) * (pair - mid) / unit
            return base + y

        def f(n: Note) -> Note:
            s, e = warp(n.start), warp(n.end)
            return replace(n, start=s, dur=max(e - s, 1e-3))
        return self._map(f)

    def humanize(self, rng: np.random.Generator, grid: Grid, ms: float = 6.0,
                 vel: float = 0.06, dur: float = 0.0, drag_ms: float = 0.0) -> "Part":
        """Seeded random timing (gaussian, sigma `ms`, plus a constant `drag_ms` lag),
        velocity (sigma `vel`) and duration (relative sigma `dur`) variations."""
        beat_ms = grid.beat_s * 1000.0

        def f(n: Note) -> Note:
            dt = (rng.normal(0, ms) + drag_ms) / beat_ms if ms or drag_ms else 0.0
            v = float(np.clip(n.vel + rng.normal(0, vel), 0.02, 1.0)) if vel else n.vel
            d = n.dur * float(np.clip(1 + rng.normal(0, dur), 0.3, 2.0)) if dur else n.dur
            return replace(n, start=n.start + dt, vel=v, dur=d)
        return self.sorted()._map(f)

    def accent(self, every: float, amount: float = 0.15, offset: float = 0.0) -> "Part":
        """Raises velocity of notes landing on multiples of `every` beats (+offset)."""
        def f(n: Note) -> Note:
            on = abs(((n.start - offset) / every) - round((n.start - offset) / every)) < 1e-6
            return replace(n, vel=min(1.0, n.vel + amount)) if on else n
        return self._map(f)

    def span(self) -> float:
        return max((n.end for n in self), default=0.0)


# ---------------------------------------------------------------- writing notes

_VEL_CHARS = {"X": 1.0, "x": 0.8, "o": 0.45, "g": 0.25}


def steps(pattern: str, pitch=36, unit: float = 0.25, vel: float = 1.0, start: float = 0.0,
          **params) -> Part:
    """Step grid -> Part. One char per `unit` beats:
        X accent (1.0)  x hit (0.8)  o soft (0.45)  g ghost (0.25)  1-9 velocity n/9
        . rest   - tie (extends the previous hit)   spaces and | are ignored.
    Velocities are multiplied by `vel`. `pitch` may be a list cycled over the hits
    (bass lines from a rhythm). Extra keyword params go into every note's `p`."""
    out = Part()
    pitches = pitch if isinstance(pitch, (list, tuple)) else [pitch]
    i, hits = 0, 0
    for ch in pattern:
        if ch in " |":
            continue
        if ch == "-" and out:
            out[-1].dur += unit
        elif ch in _VEL_CHARS or ch.isdigit():
            v = _VEL_CHARS[ch] if ch in _VEL_CHARS else int(ch) / 9.0
            p = pitches[hits % len(pitches)]
            out.append(Note(start + i * unit, unit, note_num(p), v * vel, dict(params)))
            hits += 1
        i += 1
    return out


def line(text: str, key: Key | None = None, unit: float = 1.0, start: float = 0.0,
         vel: float = 0.8, octave: int = 0, **params) -> Part:
    """Melody from tokens separated by spaces. Token = PITCH[/DUR][!|?]
        PITCH: note name, uppercase (A4, Bb3), scale degree of `key` (1..14, b3, #4, 0, -2),
               `.` or `r` rest, `~` tie (extends previous note by DUR).
               Degree suffixes ' and , shift an octave up/down (5' 1,).
        DUR:   beats as a number or fraction (/0.5, /1.5, /1/3); default `unit`.
        !      accent (+0.15 velocity)   ?  soft (-0.25 velocity)
    Example: line("1 3 5/2 r 8/0.5 7/0.5 ~/1", Key("A4", "minor"))."""
    out = Part()
    t = start
    for tok in text.split():
        v = vel
        while tok and tok[-1] in "!?":
            v += 0.15 if tok[-1] == "!" else -0.25
            tok = tok[:-1]
        head, _, d = tok.partition("/")
        dur = _frac(d) if d else unit
        if head in (".", "r"):
            t += dur
            continue
        if head == "~":
            if out:
                out[-1].dur += dur
            t += dur
            continue
        oct_shift = octave + head.count("'") - head.count(",")
        head = head.strip("',")
        if head[:1] in "ABCDEFG":      # note names are uppercase; 'b3' is a flat degree
            pitch = note_num(head) + 12 * oct_shift
        elif key is None:
            raise ValueError("scale degree %r needs a key" % head)
        else:
            pitch = key.degree(head, octave=oct_shift)
        out.append(Note(t, dur, pitch, float(np.clip(v, 0.02, 1.0)), dict(params)))
        t += dur
    return out


def _frac(s: str) -> float:
    if "/" in s:
        a, b = s.split("/", 1)
        return float(a) / float(b)
    return float(s)


def chords(symbols: list, beats_each: float = 4.0, octave: int = 3, rhythm: str | None = None,
           unit: float = 0.25, vel: float = 0.7, voiced: bool = True, center: float = 60.0,
           start: float = 0.0, **params) -> Part:
    """Chord progression -> Part. `symbols` are chord names ('Am7', 'F', 'G/B') or
    note lists. voiced=True voice-leads around `center`. `rhythm` (a steps() pattern
    for ONE chord span, e.g. 'x..x..x.') re-strikes the chord; default = held."""
    notes = [chord(s, octave) if isinstance(s, str) else [note_num(n) for n in s] for s in symbols]
    if voiced:
        notes = voice_lead(notes, center)
    out = Part()
    for i, ch in enumerate(notes):
        t0 = start + i * beats_each
        hits = steps(rhythm, 0, unit, 1.0) if rhythm else Part([Note(0, beats_each, 0, 1.0)])
        for h in hits:
            for p in ch:
                out.append(Note(t0 + h.start, h.dur, p, vel * h.vel, dict(params)))
    return out


def arp(symbols: list, pattern: str = "up", unit: float = 0.25, beats_each: float = 4.0,
        octave: int = 4, octaves: int = 1, gate: float = 0.9, vel: float = 0.7,
        start: float = 0.0, **params) -> Part:
    """Arpeggio over a chord progression: pattern 'up', 'down', 'updown' or an index
    string like '0121'; one note per `unit`, chord changes every `beats_each`."""
    out = Part()
    for i, s in enumerate(symbols):
        ch = chord(s, octave) if isinstance(s, str) else [note_num(n) for n in s]
        seq = arpeggiate(ch, pattern, octaves)
        for k in range(int(round(beats_each / unit))):
            out.append(Note(start + i * beats_each + k * unit, unit * gate, seq[k % len(seq)],
                            vel, dict(params)))
    return out


def arrange(sections: dict[str, Part], layout: list[str], beats_each: dict[str, float]) -> Part:
    """Places named sections one after another: arrange({'A': a, 'B': b}, ['A', 'A', 'B'],
    {'A': 16, 'B': 16}) -> a at 0, a at 16, b at 32. Missing names are silent sections."""
    out, t = Part(), 0.0
    for name in layout:
        out += sections.get(name, Part()).shift(t)
        t += beats_each[name]
    return out


# ---------------------------------------------------------------- automation

@dataclass
class Curve:
    """Breakpoint automation in beats: Curve([(0, 300), (16, 3000)], 'exp').
    shape: 'lin', 'exp' (geometric, for Hz and gains), 'smooth' (cosine ease),
    'step' (hold). Before the first / after the last point the value is held."""
    points: list
    shape: str = "lin"

    def at(self, beats: np.ndarray) -> np.ndarray:
        xs = np.array([p[0] for p in self.points], dtype=float)
        ys = np.array([p[1] for p in self.points], dtype=float)
        b = np.asarray(beats, dtype=float)
        if self.shape == "step":
            idx = np.clip(np.searchsorted(xs, b, side="right") - 1, 0, len(ys) - 1)
            return ys[idx]
        if self.shape == "exp":
            return np.exp(np.interp(b, xs, np.log(np.maximum(ys, 1e-9))))
        if self.shape == "smooth":
            i = np.clip(np.searchsorted(xs, b, side="right") - 1, 0, max(len(xs) - 2, 0))
            if len(xs) < 2:
                return np.full_like(b, ys[0])
            x0, x1 = xs[i], xs[i + 1]
            u = np.clip((b - x0) / np.maximum(x1 - x0, 1e-9), 0, 1)
            w = 0.5 - 0.5 * np.cos(np.pi * u)
            return ys[i] + (ys[i + 1] - ys[i]) * w
        return np.interp(b, xs, ys)

    def render(self, grid: Grid, n: int, start_beat: float = 0.0) -> np.ndarray:
        """Per-sample values for n samples starting at `start_beat`."""
        beats = start_beat + np.arange(n) / (grid.beat_s * SR)
        return self.at(beats)


def lfo(grid: Grid, n: int, period_beats: float, lo: float, hi: float, shape: str = "sine",
        phase: float = 0.0, start_beat: float = 0.0) -> np.ndarray:
    """Tempo-synced LFO, per sample. Loop-safe when the loop length is a multiple of
    period_beats. shape: sine, tri, saw, square."""
    x = (start_beat + np.arange(n) / (grid.beat_s * SR)) / period_beats + phase
    x -= np.floor(x)
    if shape == "sine":
        u = 0.5 - 0.5 * np.cos(2 * np.pi * x)
    elif shape == "tri":
        u = 1 - np.abs(2 * x - 1)
    elif shape == "saw":
        u = x
    else:
        u = (x < 0.5).astype(float)
    return lo + (hi - lo) * u
