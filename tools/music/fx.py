"""Effects on (2, n) float64 stereo arrays: pedalboard where it is better (reverb,
compressor, limiter, chorus, phaser, EQ), numpy for what must be tempo- or
loop-aware (sidechain ducking, tempo-synced delay, stereo tools, saturation,
convolution reverb with a seeded synthetic IR).

Inside a loop stem, wrap chains in ctx.fx(x, lambda y: ...) so state crosses the
seam. LFO-based effects must use snap_rate() so the loop holds whole LFO cycles.
"""
from __future__ import annotations

import numpy as np
import pedalboard as pb
from scipy.signal import fftconvolve, lfilter

from recur import SR, onepole, svf
from seq import Grid


def board(x: np.ndarray, *plugins) -> np.ndarray:
    """Runs pedalboard plugins in series on a (2, n) or (n,) array (latency compensated)."""
    y = pb.Pedalboard(list(plugins))(np.ascontiguousarray(x, dtype=np.float32), SR)
    return y.astype(np.float64)


def db(v: float) -> float:
    return 10 ** (v / 20.0)


def snap_rate(rate_hz: float, loop_s: float) -> float:
    """Nearest LFO rate that completes a whole number of cycles per loop (seam-safe)."""
    return max(1, round(rate_hz * loop_s)) / loop_s


# ---------------------------------------------------------------- EQ / filters

def hp(x, hz: float, q: float = 0.707):
    return np.stack([svf(c, hz, q, "hp") for c in np.atleast_2d(x)])


def lp(x, cutoff, q: float = 0.707):
    """Low-pass; cutoff may be a per-sample array (automation)."""
    return np.stack([svf(c, cutoff, q, "lp") for c in np.atleast_2d(x)])


def eq(x, low_hz=None, low_db=0.0, high_hz=None, high_db=0.0, peaks=(), hp_hz=None, lp_hz=None):
    """Shelves, peaks [(hz, db, q)], optional hp/lp, via pedalboard biquads."""
    chain = []
    if hp_hz:
        chain.append(pb.HighpassFilter(hp_hz))
    if low_hz:
        chain.append(pb.LowShelfFilter(low_hz, low_db))
    for f, g, q in peaks:
        chain.append(pb.PeakFilter(f, g, q))
    if high_hz:
        chain.append(pb.HighShelfFilter(high_hz, high_db))
    if lp_hz:
        chain.append(pb.LowpassFilter(lp_hz))
    return board(x, *chain) if chain else x


# ---------------------------------------------------------------- dynamics

def compress(x, threshold_db=-18.0, ratio=3.0, attack_ms=10.0, release_ms=120.0, makeup_db=0.0,
             mix: float = 1.0):
    """Bus/glue compression (parallel when mix < 1)."""
    y = board(x, pb.Compressor(threshold_db, ratio, attack_ms, release_ms), pb.Gain(makeup_db))
    return y if mix >= 1 else x * (1 - mix) + y * mix


def limit(x, ceiling_db: float = -1.0, release_ms: float = 80.0, true_peak: bool = True):
    """Look-ahead brick-wall limiter, no makeup gain."""
    return board(x, pb.BrickwallLimiter(ceiling_db, release_ms, 5.0, true_peak))


def duck(n: int, grid: Grid, hits_beats, depth_db: float = -8.0, attack_ms: float = 4.0,
         release_beats: float = 0.4, curve: float = 2.0, loop_beats: float | None = None) -> np.ndarray:
    """Sidechain-style gain curve (n,) from trigger times (e.g. the kick Part's starts):
    dips to depth_db within attack_ms, recovers over release_beats. Wraps across the
    loop when loop_beats is given. Multiply a stem by it: x * duck(...)."""
    g = np.zeros(n)
    rel = int(release_beats * grid.beat_s * SR)
    att = max(1, int(attack_ms * SR / 1000))
    shape = np.concatenate([np.linspace(0, 1, att, endpoint=False),
                            1 - np.linspace(0, 1, rel) ** (1 / curve)])
    for b in hits_beats:
        if loop_beats:
            b = b % loop_beats
        s = int(round(b * grid.beat_s * SR)) - att
        for off in (s, s - n, s + n):
            i0, i1 = max(off, 0), min(off + len(shape), n)
            if i1 > i0:
                g[i0:i1] = np.maximum(g[i0:i1], shape[i0 - off:i1 - off])
    return db(depth_db) ** g


def gate_pattern(n: int, grid: Grid, pattern: str, unit: float = 0.25, floor_db: float = -40.0,
                 smooth_ms: float = 3.0) -> np.ndarray:
    """Trance-gate gain (n,) from a steps pattern ('x' open, '.' closed), repeated."""
    beat_n = grid.beat_s * SR
    cells = [c != "." for c in pattern if c not in " |"]
    idx = (np.arange(n) / (unit * beat_n)).astype(int) % len(cells)
    g = np.where(np.array(cells)[idx], 1.0, db(floor_db))
    return onepole(g, 1000.0 / (2 * np.pi * smooth_ms))


# ---------------------------------------------------------------- saturation / colour

def saturate(x, drive_db: float = 6.0, mix: float = 1.0, asym: float = 0.0):
    """tanh saturation with level compensation; asym adds even harmonics."""
    k = db(drive_db)
    y = np.tanh(k * x + asym) - np.tanh(asym)
    y /= np.tanh(k) if k > 1 else k
    return x * (1 - mix) + y * mix


def bitcrush(x, bits: float = 10.0):
    return board(x, pb.Bitcrush(bits))


# ---------------------------------------------------------------- stereo

def width(x, amount: float = 1.0):
    """Mid/side width: 0 mono, 1 unchanged, >1 wider."""
    m, s = (x[0] + x[1]) / 2, (x[0] - x[1]) / 2 * amount
    return np.stack([m + s, m - s])


def mono_below(x, hz: float = 150.0):
    """Keeps the lows centred (side channel high-passed)."""
    m, s = (x[0] + x[1]) / 2, (x[0] - x[1]) / 2
    s = svf(s, hz, 0.707, "hp")
    return np.stack([m + s, m - s])


def haas(x, ms: float = 12.0, side: int = 1):
    """Delays one channel a few ms (wide image from a mono source)."""
    y = np.array(x, dtype=np.float64, copy=True)
    d = int(ms * SR / 1000)
    y[side] = np.concatenate([np.zeros(d), y[side][:-d]]) if d else y[side]
    return y


def autopan(x, rate_hz: float, depth: float = 0.5, loop_s: float | None = None):
    """Sine autopan; pass loop_s to snap the rate for a seamless loop."""
    r = snap_rate(rate_hz, loop_s) if loop_s else rate_hz
    ph = 2 * np.pi * r * np.arange(x.shape[1]) / SR
    p = depth * np.sin(ph)
    return np.stack([x[0] * np.sqrt(1 - p) / 1.0, x[1] * np.sqrt(1 + p)]) / np.sqrt(1 + depth / 2)


# ---------------------------------------------------------------- modulation

def mod_delay(x: np.ndarray, delay_samples: np.ndarray) -> np.ndarray:
    """Reads mono x through a time-varying delay (linear interpolation)."""
    idx = np.arange(len(x)) - delay_samples
    return np.interp(idx, np.arange(len(x)), x, left=0.0)


def chorus(x, loop_s: float, rate_hz: float = 0.6, depth_ms: float = 3.0, base_ms: float = 14.0,
           mix: float = 0.4, voices: int = 2):
    """Numpy stereo chorus, LFOs snapped to whole cycles per loop (seam-safe without
    loop_process phase issues). Voices spread across L/R with offset phases."""
    r = snap_rate(rate_hz, loop_s)
    t = np.arange(x.shape[1]) / SR
    out = np.array(x, dtype=np.float64, copy=True) * (1 - mix * 0.5)
    for v in range(voices):
        for ch in (0, 1):
            ph = 2 * np.pi * (r * t + v / voices + ch * 0.25)
            d = (base_ms + depth_ms * np.sin(ph)) * SR / 1000
            out[ch] += mix / voices * mod_delay(x[ch], d)
    return out


def pb_chorus(x, loop_s: float, rate_hz=0.8, depth=0.25, centre_ms=7.0, feedback=0.0, mix=0.5):
    return board(x, pb.Chorus(snap_rate(rate_hz, loop_s), depth, centre_ms, feedback, mix))


def phaser(x, loop_s: float, rate_hz=0.3, depth=0.6, centre_hz=1200.0, feedback=0.3, mix=0.5):
    return board(x, pb.Phaser(snap_rate(rate_hz, loop_s), depth, centre_hz, feedback, mix))


def rotary(x, loop_s: float, rate_hz: float = 6.5, depth: float = 0.6):
    """Leslie-like: horn doppler (mod delay) + amplitude/pan swirl, for organs."""
    r = snap_rate(rate_hz, loop_s)
    t = np.arange(x.shape[1]) / SR
    mono = (x[0] + x[1]) / 2
    out = []
    for ch, off in ((0, 0.0), (1, 0.5)):
        ph = 2 * np.pi * (r * t + off)
        d = (1.2 + 0.6 * depth * np.sin(ph)) * SR / 1000
        y = mod_delay(mono, d) * (1 - 0.35 * depth * (0.5 + 0.5 * np.cos(ph)))
        out.append(y)
    return np.stack(out)


# ---------------------------------------------------------------- delay / reverb

def delay(x, grid: Grid, beats: float = 0.75, feedback: float = 0.35, mix: float = 0.25,
          pingpong: bool = True, tone_hz: float = 4500.0, hp_hz: float = 150.0):
    """Tempo-synced echo; each repeat is low-passed (tape-ish), ping-pong optional.
    Computed echo by echo (exact, fast); repeats stop below -60 dB."""
    d = int(round(beats * grid.beat_s * SR))
    n = x.shape[1]
    wet = np.zeros_like(x)
    src = np.stack([svf(c, hp_hz, 0.707, "hp") for c in x])
    if pingpong:
        src = np.stack([src.mean(0), np.zeros(n)])
    g, k = 1.0, 1
    b, a = [1 - np.exp(-2 * np.pi * tone_hz / SR)], [1, -np.exp(-2 * np.pi * tone_hz / SR)]
    while g > 1e-3 and k * d < n:
        src = lfilter(b, a, src, axis=1)
        if pingpong:
            src = src[::-1]
        wet[:, k * d:] += g * src[:, :n - k * d]
        g *= feedback
        k += 1
    return x + mix * wet


def reverb(x, size: float = 0.6, damping: float = 0.5, wet: float = 0.25, dry: float = 1.0,
           width_: float = 1.0, predelay_ms: float = 0.0, hp_hz: float = 200.0):
    """Algorithmic reverb (pedalboard Freeverb), high-passed send, optional predelay."""
    send = hp(x, hp_hz) if hp_hz else x
    if predelay_ms:
        d = int(predelay_ms * SR / 1000)
        send = np.concatenate([np.zeros((2, d)), send[:, :-d]], axis=1)
    w = board(send, pb.Reverb(room_size=size, damping=damping, wet_level=1.0, dry_level=0.0,
                              width=width_))
    return dry * x + wet * w


def make_ir(rng: np.random.Generator, seconds: float = 2.2, predelay_ms: float = 15.0,
            damp_hz: float = 6000.0, early: int = 12) -> np.ndarray:
    """Seeded stereo hall IR: sparse early reflections + decorrelated exponential tail
    that darkens over time. Unit energy per channel. (2, m)."""
    m = int(seconds * SR)
    t = np.arange(m) / SR
    out = []
    for ch in range(2):
        tail = rng.standard_normal(m) * np.exp(-6.9 * t / seconds)
        cut = damp_hz * np.exp(-t / (seconds * 0.6)) + 400
        tail = svf(tail, cut, 0.6, "lp")
        er = np.zeros(m)
        for _ in range(early):
            i = int(rng.uniform(0.004, 0.06) * SR)
            er[i] += rng.uniform(0.2, 0.7) * rng.choice([-1, 1])
        tail[:int(0.008 * SR)] *= np.linspace(0, 1, int(0.008 * SR))
        ir = np.concatenate([np.zeros(int(predelay_ms * SR / 1000)), er + tail])[:m]
        out.append(ir / np.sqrt(np.sum(ir ** 2)))
    return np.stack(out)


def conv_reverb(x, ir: np.ndarray, wet: float = 0.2, dry: float = 1.0, hp_hz: float = 180.0):
    """Convolution reverb (scipy fftconvolve), true stereo-ish: L->L, R->R with
    decorrelated IRs. Output length = input length (use inside ctx.fx for loops)."""
    send = hp(x, hp_hz) if hp_hz else x
    w = np.stack([fftconvolve(send[c], ir[c])[:x.shape[1]] for c in (0, 1)])
    return dry * x + wet * w
