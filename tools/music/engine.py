"""Rendering core: the per-song context, note playback into seamless loops, and
steady-state processing of effects across the loop seam.

A voice is a function `voice(nc: NoteCtx) -> np.ndarray` returning mono (m,) or
stereo (2, m) audio for one note (gate + release). `Ctx.play` places every note
on the bar grid and WRAPS anything past the loop end (release tails, reverb,
humanized late notes) back to the loop start, which is exactly what an endless
playback would hear. Stems are (2, n) float64 arrays, n = whole bars.

Effects with memory (reverb, delay, compressors, filters) must see the loop as
endless: `Ctx.fx(x, fn)` runs fn on three copies and keeps the middle one, so the
seam sample-continues (any LFO inside fn must complete whole cycles per loop:
see fx.snap_rate).
"""
from __future__ import annotations

from dataclasses import dataclass, field

import numpy as np

from recur import SR
from seq import Curve, Grid, Note, Part, lfo, rng_for
from theory import Key, hz


def parse_key(text: str) -> Key:
    """'A minor', 'D dorian', 'G major' -> Key with tonic in octave 3."""
    tonic, _, scale = text.partition(" ")
    return Key(tonic + "3", scale.strip() or "major")


@dataclass
class NoteCtx:
    """Everything a voice needs to render one note."""
    note: Note
    hz: float                 # pitch in Hz (pitch + p['cents'])
    vel: float                # 0..1
    gate: float               # seconds the key is held
    rng: np.random.Generator  # per-note, deterministic
    beat_s: float
    t: float                  # start time in the loop (s)
    glide_from: float | None = None   # previous pitch (Hz) when legato
    legato: bool = False      # tied to the previous note: skip the attack
    _curves: dict = field(default_factory=dict)
    _grid: Grid | None = None

    @property
    def p(self) -> dict:
        return self.note.p

    def curve(self, name: str, m: int, default: float = 0.0) -> np.ndarray:
        """Automation `name` (given to play(auto=...)) over m samples from the note start."""
        c = self._curves.get(name)
        if c is None:
            return np.full(m, float(self.p.get(name, default)))
        return c.render(self._grid, m, self.note.start)


def pan_mono(x: np.ndarray, pan: float = 0.0) -> np.ndarray:
    """Equal-power pan, -1 left .. +1 right, mono -> (2, n) (centre = -3 dB per side)."""
    a = (np.clip(pan, -1, 1) + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)]) * np.sqrt(2)


def to_stereo(x: np.ndarray, pan: float = 0.0) -> np.ndarray:
    if x.ndim == 1:
        return pan_mono(x, pan)
    if pan:
        gl, gr = min(1.0, 1 - pan), min(1.0, 1 + pan)
        return np.stack([x[0] * gl, x[1] * gr])
    return x


def add_wrapped(out: np.ndarray, y: np.ndarray, start: int) -> None:
    """Adds y (2, m) into the loop buffer out (2, n) at `start`, wrapping around."""
    n = out.shape[1]
    s = start % n
    i = 0
    m = y.shape[1]
    while i < m:
        k = min(m - i, n - s)
        out[:, s:s + k] += y[:, i:i + k]
        i += k
        s = 0


def wrap(x: np.ndarray, n: int) -> np.ndarray:
    """Folds a (2, m >= n) render into an n-sample loop (tail added onto the head)."""
    out = np.zeros((x.shape[0], n))
    add_wrapped(out, x, 0)
    return out


def loop_process(x: np.ndarray, fn) -> np.ndarray:
    """Steady-state processing of a loop: fn sees x three times in a row, the middle
    copy is kept, so state (reverb tail, compressor gain) carries across the seam."""
    n = x.shape[-1]
    y = fn(np.concatenate([x, x, x], axis=-1))
    return np.ascontiguousarray(y[..., n:2 * n])


class Ctx:
    """Per-song render context handed to every stem function."""

    def __init__(self, meta: dict, seed: int | None = None):
        self.meta = meta
        self.grid = Grid(float(meta["bpm"]), int(meta.get("beats_per_bar", 4)))
        self.bars = int(meta["bars"])
        self.loop_beats = self.grid.bars(self.bars)
        exact = self.loop_beats * self.grid.beat_s * SR
        self.n = int(round(exact))
        if abs(exact - self.n) > 1e-6:
            import sys
            print("warning: %g BPM gives %.2f samples per loop (not whole); prefer a BPM dividing "
                  "%d (e.g. 96 100 105 112 120 126 135 140 144 150 160 168)"
                  % (self.grid.bpm, exact, int(round(60 * SR * self.loop_beats))), file=sys.stderr)
        self.seconds = self.n / SR
        self.key = parse_key(meta.get("key", "A minor"))
        self.seed = int(meta.get("seed", 1) if seed is None else seed)

    # -- helpers -----------------------------------------------------------
    def rng(self, *keys) -> np.random.Generator:
        return rng_for(self.seed, *keys)

    def silence(self) -> np.ndarray:
        return np.zeros((2, self.n))

    def curve(self, c: Curve) -> np.ndarray:
        """Per-sample automation over the whole loop."""
        return c.render(self.grid, self.n)

    def lfo(self, period_beats: float, lo: float, hi: float, shape: str = "sine",
            phase: float = 0.0) -> np.ndarray:
        return lfo(self.grid, self.n, period_beats, lo, hi, shape, phase)

    def fx(self, x: np.ndarray, fn) -> np.ndarray:
        """Applies fn (any (2, m) -> (2, m) chain) as if the loop played forever."""
        return loop_process(x, fn)

    def smp(self, beats: float) -> int:
        return self.grid.smp(beats)

    def place(self, x: np.ndarray, beat: float, end: bool = False, out: np.ndarray | None = None) -> np.ndarray:
        """Drops a one-shot (mono or stereo) into a (2, n) loop at `beat` (or ending at
        `beat` when end=True, e.g. a riser landing on the downbeat), wrapping."""
        out = self.silence() if out is None else out
        y = to_stereo(np.asarray(x, dtype=np.float64))
        s = self.grid.smp(beat) - (y.shape[1] if end else 0)
        add_wrapped(out, y, s)
        return out

    def gm(self, part: Part, **kw) -> np.ndarray:
        """FluidSynth render of a Part into a (2, n) loop (see gm.render for options)."""
        import gm
        return gm.render(part, self.grid, self.n, **kw)

    # -- playback ----------------------------------------------------------
    def play(self, part: Part, voice, name: str = "part", *, legato: bool = False,
             gain: float = 1.0, pan: float = 0.0, auto: dict | None = None,
             xfade_ms: float = 4.0) -> np.ndarray:
        """Renders a Part with a voice into a (2, n) seamless loop.

        legato=True plays a monophonic line: a note starting before (or exactly when)
        the previous one ends cuts it with a short crossfade and receives
        glide_from/legato so the voice can slide instead of re-attacking.
        auto: {name: Curve} readable by voices through nc.curve(name, m)."""
        out = np.zeros((2, self.n))
        beat_n = self.grid.beat_s * SR
        notes = part.sorted()
        pending = None          # (audio (2, m), start sample) of the previous mono voice
        prev = None
        xf = max(1, int(xfade_ms * SR / 1000))
        for i, nt in enumerate(notes):
            tied = legato and prev is not None and prev.end >= nt.start - 1e-6
            start = int(round(nt.start * beat_n))
            nc = NoteCtx(
                note=nt, hz=hz(nt.pitch) * 2 ** (nt.p.get("cents", 0.0) / 1200.0), vel=nt.vel,
                gate=max(nt.dur * self.grid.beat_s, 0.005), rng=rng_for(self.seed, name, i),
                beat_s=self.grid.beat_s, t=(start % self.n) / SR,
                glide_from=(hz(prev.pitch) if tied else None), legato=tied,
                _curves=auto or {}, _grid=self.grid)
            y = to_stereo(np.asarray(voice(nc), dtype=np.float64), nt.p.get("pan", pan)) * gain
            if pending is not None:
                py, ps = pending
                if legato:
                    cut = start - ps
                    if 0 < cut < py.shape[1] and (tied or nt.start < prev.end):
                        e = min(py.shape[1], cut + xf)
                        py = py[:, :e].copy()
                        py[:, cut:e] *= np.linspace(1, 0, e - cut)
                add_wrapped(out, py, ps)
            pending = (y, start)
            prev = nt
        if pending is not None:
            add_wrapped(out, *pending)
        return out
