"""Reusable sound 'voices' (building blocks) combined by the cue recipes."""
from __future__ import annotations

import numpy as np

import dsp


def thump(f_start: float, f_end: float, seconds: float, tau: float = 0.06) -> np.ndarray:
    """Low sine thump with a fast pitch drop (kick / impact body)."""
    freq = dsp.exp_ramp(f_start, f_end, min(seconds, 0.08))
    freq = np.concatenate([freq, np.full(dsp.n_samples(seconds) - len(freq), f_end)])
    return dsp.sine(freq, seconds) * dsp.env_exp(seconds, tau) * dsp.env_ad(seconds, 0.002, 0.0)


def tick(rng: np.random.Generator, center: float, seconds: float = 0.012, q: float = 2.0) -> np.ndarray:
    """Very short band-passed noise transient."""
    x = dsp.white(rng, seconds) * dsp.env_exp(seconds, seconds / 5)
    return dsp.svf(x, center, q, "bp")


def blip(freq: float, seconds: float, tau: float, harmonics: float = 0.25) -> np.ndarray:
    """Soft sine blip with a touch of 2nd/3rd harmonic."""
    tone = dsp.additive(freq, seconds, [(1, 1.0), (2, harmonics), (3, harmonics * 0.3)])
    return tone * dsp.env_exp(seconds, tau) * dsp.env_ad(seconds, 0.002, 0.0)


def bell(freq: float, seconds: float, brightness: float = 1.0) -> np.ndarray:
    """Inharmonic struck bell: each partial decays at its own rate."""
    partials = [(0.5, 0.35, 1.0), (1.0, 1.0, 0.8), (1.19, 0.4 * brightness, 0.45), (1.5, 0.3, 0.5),
                (2.0, 0.45 * brightness, 0.35), (2.74, 0.25 * brightness, 0.22),
                (3.76, 0.15 * brightness, 0.15), (5.4, 0.08 * brightness, 0.08)]
    t = dsp.t_axis(seconds)
    out = np.zeros_like(t)
    for ratio, amp, life in partials:
        f = freq * ratio
        if f < dsp.SR * 0.45:
            out += amp * np.sin(2 * np.pi * f * t) * np.exp(-t / (life * seconds / 2.5))
    return out * dsp.env_ad(seconds, 0.001, 0.0)


def chime(freq: float, seconds: float) -> np.ndarray:
    """Gentle glassy chime (near-harmonic partials, soft attack)."""
    t = dsp.t_axis(seconds)
    out = (np.sin(2 * np.pi * freq * t) * np.exp(-t / (seconds * 0.35))
           + 0.35 * np.sin(2 * np.pi * freq * 2.0 * t) * np.exp(-t / (seconds * 0.18))
           + 0.12 * np.sin(2 * np.pi * freq * 3.01 * t) * np.exp(-t / (seconds * 0.1)))
    return out * dsp.env_ad(seconds, 0.004, 0.0)


def brass(freq: float, seconds: float, rng: np.random.Generator, detune_cents: float = 7.0) -> np.ndarray:
    """Brass-like note: detuned saws through an envelope-following low-pass."""
    voices = np.zeros(dsp.n_samples(seconds))
    for cents in (-detune_cents, 0.0, detune_cents):
        drift = 1.0 + 0.002 * np.sin(2 * np.pi * rng.uniform(4.5, 6.0) * dsp.t_axis(seconds))
        voices += dsp.saw(freq * 2 ** (cents / 1200) * drift, seconds, harmonics=30)
    env = dsp.env_adsr(seconds, 0.025, 0.12, 0.7, min(0.25, seconds * 0.4))
    cutoff = 600 + 3800 * env
    return dsp.svf(voices / 3, cutoff, 0.9, "lp") * env


def paper(rng: np.random.Generator, seconds: float, f_from: float, f_to: float,
          attack: float = 0.3, q: float = 1.2) -> np.ndarray:
    """Card/paper slide: noise through a sweeping band-pass, swelling then fading."""
    x = dsp.white(rng, seconds)
    sweep = dsp.exp_ramp(f_from, f_to, seconds)
    shaped = dsp.svf(x, sweep, q, "bp")
    t = np.linspace(0, 1, len(x))
    env = np.where(t < attack, (t / attack) ** 1.5, ((1 - t) / (1 - attack)) ** 2)
    # Fibrous texture: fast random amplitude flutter.
    flutter = 0.7 + 0.3 * dsp.svf(rng.standard_normal(len(x)), 180.0, 0.7, "lp") * 4
    return shaped * env * np.clip(flutter, 0.2, 1.3)


def whoosh(rng: np.random.Generator, seconds: float, f_from: float, f_peak: float, f_to: float,
           peak_at: float = 0.5, q: float = 1.5) -> np.ndarray:
    """Pink noise through a band-pass sweeping up to f_peak then down, louder at the peak."""
    n = dsp.n_samples(seconds)
    split = int(n * peak_at)
    sweep = np.concatenate([
        f_from * (f_peak / f_from) ** (np.linspace(0, 1, split) ** 1.4),
        f_peak * (f_to / f_peak) ** np.linspace(0, 1, n - split),
    ])
    x = dsp.svf(dsp.pink(rng, seconds), sweep, q, "bp")
    t = np.linspace(0, 1, n)
    env = np.where(t < peak_at, (t / peak_at) ** 2, ((1 - t) / (1 - peak_at)) ** 1.5)
    return x * env


def screech(rng: np.random.Generator, seconds: float, f0: float) -> np.ndarray:
    """Rubber squeal: jittery FM sine plus band-limited hiss."""
    t = dsp.t_axis(seconds)
    jitter = dsp.svf(rng.standard_normal(len(t)), 25.0, 0.7, "lp") * 60
    carrier = f0 * (1 + 0.03 * np.sin(2 * np.pi * 11 * t)) + jitter * f0 / 40
    tone = dsp.sine(carrier, seconds) + 0.3 * dsp.sine(carrier * 2.01, seconds)
    hiss = dsp.svf(dsp.white(rng, seconds), f0 * 1.5, 2.0, "bp") * 0.6
    return tone + hiss
