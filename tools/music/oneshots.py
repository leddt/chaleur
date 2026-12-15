"""Synthesized SFX-like one-shots for linear cues (the trailer): engines, revs,
pass-bys, whooshes, reverse cymbals, a gear-lever clack and a card tick.
All return stereo (2, m) float64 at SR; place them with ctx.place(x, beat[, end]).
Deterministic: every function takes a seeded rng.
"""
from __future__ import annotations

import numpy as np

import drums
import osc
from engine import pan_mono
from recur import SR, svf


def engine(rng, f: np.ndarray, gain: float = 0.5, rough: float = 0.25, bright: float = 1.0) -> np.ndarray:
    """Combustion engine (mono): one sharp pulse per firing at f (Hz, per sample),
    per-firing jitter and an uneven 4-cycle burble, exhaust resonances, drive.
    Idle V8 ~ 40 Hz firing; a rev climbs to ~250 Hz."""
    f = np.asarray(f, dtype=np.float64)
    n = len(f)
    ph = np.cumsum(f) / SR + rng.random()
    cyc = np.floor(ph).astype(np.int64)
    frac = ph - cyc
    amp = 1.0 + rough * rng.standard_normal(int(cyc.max()) + 2)
    burble = np.array([1.0, 0.72, 0.9, 0.6])
    pulse = amp[cyc] * burble[cyc % 4] * np.exp(-frac * 7.0)
    pulse -= pulse.mean()
    body = svf(pulse, np.clip(f * 3.0 + 160, 60, 9000), 1.1, "lp")
    pipe = svf(pulse, 380.0, 3.0, "bp") + 0.6 * svf(pulse, 120.0, 2.0, "bp")
    hiss = svf(rng.standard_normal(n), np.clip(f * 8 + 600, 200, 12000), 0.9, "bp") * (0.05 + 0.25 * bright * f / 250)
    x = np.tanh(2.2 * (body + 0.5 * pipe + hiss * np.abs(body).mean() * 4))
    return x * gain


def idle_rpm(rng, seconds: float, base: float = 38.0, wobble: float = 0.04) -> np.ndarray:
    """Firing frequency of an idling engine: base Hz with a slow uneven wander."""
    n = osc.n_of(seconds)
    w = svf(rng.standard_normal(n), 1.5, 0.7, "lp")
    w /= np.abs(w).max() + 1e-9
    return base * (1 + wobble * w)


def rev_curve(seconds: float, f0: float = 45.0, f1: float = 260.0, shifts: tuple = (), dip: float = 0.62) -> np.ndarray:
    """Accelerating rev (exponential climb), with optional gear shifts at fractions of
    `seconds` (the firing frequency drops to dip x, then climbs again)."""
    n = osc.n_of(seconds)
    u = np.linspace(0, 1, n)
    edges = [0.0, *shifts, 1.0]
    out = np.empty(n)
    for i, (a, b) in enumerate(zip(edges, edges[1:])):
        sel = (u >= a) & (u <= b)
        lo = f0 * (f1 / f0) ** a * (dip if i else 1.0)
        hi = f0 * (f1 / f0) ** b
        v = (u[sel] - a) / max(b - a, 1e-9)
        out[sel] = lo * (hi / lo) ** (v ** 0.8)
    return out


def rev(rng, seconds: float, f0=45.0, f1=260.0, shifts=(), gain=0.5) -> np.ndarray:
    """Engine-rev riser: rpm climb with gear shifts, crescendo, stereo spread."""
    f = rev_curve(seconds, f0, f1, shifts)
    u = np.linspace(0, 1, len(f))
    a = engine(rng, f, 1.0, 0.18, 1.4) * (0.25 + 0.75 * u ** 1.4)
    b = engine(rng, f * 1.007, 1.0, 0.18, 1.4) * (0.25 + 0.75 * u ** 1.4)
    x = np.stack([a * 0.8 + 0.2 * b, b * 0.8 + 0.2 * a])
    x[:, -osc.n_of(0.012):] *= np.linspace(1, 0, osc.n_of(0.012))
    return x * gain


def pass_by(rng, seconds: float = 1.6, f: float = 210.0, gain: float = 0.6, direction: int = 1) -> np.ndarray:
    """Car passing at speed: doppler drop (~5 semitones) around the middle, loudness
    bump, pan sweep L->R (direction=-1: R->L). Peak at seconds/2."""
    n = osc.n_of(seconds)
    u = np.linspace(-1, 1, n)
    k = 2 ** (2.5 / 12 * -np.tanh(u * 3.0))
    car = engine(rng, f * k, 1.0, 0.15, 1.6)
    env = 1 / (1 + (u * 3.2) ** 2)
    wind = svf(rng.standard_normal(n), 900 + 2500 * env, 0.8, "bp") * env * 0.6
    pan = np.clip(u * 1.2 * direction, -1, 1)
    x = pan_mono((car + wind) * env, 0.0)
    a = (pan + 1) * np.pi / 4
    x = np.stack([x[0] * np.cos(a) * np.sqrt(2), x[1] * np.sin(a) * np.sqrt(2)])
    fade = osc.n_of(0.02)
    x[:, :fade] *= np.linspace(0, 1, fade)
    x[:, -fade:] *= np.linspace(1, 0, fade)
    return x * gain


def whoosh(rng, seconds: float = 0.6, f0: float = 400.0, f1: float = 5000.0, peak: float = 0.5,
           gain: float = 0.4) -> np.ndarray:
    """Air whoosh for a whip-pan: band-pass noise sweeping up to f1 at `peak` (fraction of
    seconds) then back down; loudness peaks there. Place at cut_beat - peak*seconds."""
    n = osc.n_of(seconds)
    u = np.linspace(0, 1, n)
    shape = np.where(u < peak, u / peak, (1 - u) / (1 - peak))
    cut = f0 * (f1 / f0) ** shape
    env = shape ** 2.2
    l, r = (svf(rng.standard_normal(n), cut, 1.4, "bp") for _ in range(2))
    pan = np.clip((u - peak) * 1.6, -0.8, 0.8)
    a = (pan + 1) * np.pi / 4
    return np.stack([l * np.cos(a), r * np.sin(a)]) * np.sqrt(2) * env * gain


def reverse_cymbal(rng, seconds: float, decay: float = 1.6, gain: float = 1.0) -> np.ndarray:
    """Reversed crash swelling into the downbeat: place with end=True on the hit."""
    y = np.asarray(drums.cymbal(rng, 1.0, decay=decay))
    m = osc.n_of(seconds)
    if y.shape[-1] < m:
        y = np.pad(y, (0, m - y.shape[-1]))
    y = y[:m][::-1] * np.linspace(0, 1, m) ** 1.5
    y[-osc.n_of(0.004):] *= np.linspace(1, 0, osc.n_of(0.004))
    return pan_mono(y * gain * 2.0, 0.0) * np.array([[1.0], [0.92]])


def clack(rng, gain: float = 0.7) -> np.ndarray:
    """Gear lever slammed into a notch: metal click, wooden thunk, second click 22 ms later."""
    s = 0.35
    t = osc.t_axis(s)
    click = svf(rng.standard_normal(len(t)), 3200, 2.5, "bp") * np.exp(-t / 0.004)
    ring = sum(np.sin(2 * np.pi * f * t) for f in (1870.0, 2930.0, 4410.0)) / 3 * np.exp(-t / 0.03)
    thunk = osc.sine(150 * (1 + 0.6 * np.exp(-t / 0.01)), s) * np.exp(-t / 0.045)
    x = click + 0.3 * ring + 0.9 * thunk
    d = int(0.022 * SR)
    x[d:] += 0.5 * click[:-d] + 0.2 * ring[:-d]
    return pan_mono(np.tanh(1.5 * x) * gain, 0.1)


def tick(rng, gain: float = 0.35, pan: float = 0.0) -> np.ndarray:
    """Card flip accent: short paper swish + snap."""
    s = 0.12
    t = osc.t_axis(s)
    sw = svf(rng.standard_normal(len(t)), 2000 + 6000 * t / s, 1.2, "bp") * np.sin(np.pi * t / s) ** 2
    snap = svf(rng.standard_normal(len(t)), 5000, 0.8, "hp") * np.exp(-np.maximum(t - 0.08, 0) / 0.004) * (t >= 0.08)
    return pan_mono((0.6 * sw + snap) * gain, pan)
