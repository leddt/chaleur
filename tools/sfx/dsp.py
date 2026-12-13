"""Small numpy-only DSP toolkit used by the cue recipes.

Everything is mono float64 at SR. Randomness always comes from an explicit
numpy Generator so renders are deterministic.
"""
from __future__ import annotations

import math

import numpy as np

SR = 44100


# ---------------------------------------------------------------- time / util

def n_samples(seconds: float) -> int:
    return max(1, int(round(seconds * SR)))


def t_axis(seconds: float) -> np.ndarray:
    return np.arange(n_samples(seconds)) / SR


def silence(seconds: float) -> np.ndarray:
    return np.zeros(n_samples(seconds))


def mix_at(dest: np.ndarray, src: np.ndarray, at_seconds: float, gain: float = 1.0) -> np.ndarray:
    """Adds `src` into `dest` starting at `at_seconds`, growing `dest` if needed."""
    start = int(round(at_seconds * SR))
    end = start + len(src)
    if end > len(dest):
        dest = np.concatenate([dest, np.zeros(end - len(dest))])
    dest[start:end] += src * gain
    return dest


def ramp(start: float, end: float, seconds: float, curve: float = 1.0) -> np.ndarray:
    """Interpolates start->end; curve > 1 is slow-then-fast, < 1 fast-then-slow."""
    x = np.linspace(0.0, 1.0, n_samples(seconds)) ** curve
    return start + (end - start) * x


def exp_ramp(start: float, end: float, seconds: float) -> np.ndarray:
    """Geometric interpolation (musical for frequencies)."""
    return start * (end / start) ** np.linspace(0.0, 1.0, n_samples(seconds))


def midi_hz(note: float) -> float:
    return 440.0 * 2.0 ** ((note - 69.0) / 12.0)


# ---------------------------------------------------------------- oscillators

def _phase(freq, seconds: float) -> np.ndarray:
    n = n_samples(seconds)
    f = np.broadcast_to(np.asarray(freq, dtype=float), (n,))
    return 2.0 * np.pi * np.cumsum(f) / SR


def sine(freq, seconds: float, phase0: float = 0.0) -> np.ndarray:
    return np.sin(_phase(freq, seconds) + phase0)


def additive(freq, seconds: float, partials: list[tuple[float, float]]) -> np.ndarray:
    """Sum of sines at freq*ratio with amplitude, skipping partials above Nyquist."""
    ph = _phase(freq, seconds)
    f = np.broadcast_to(np.asarray(freq, dtype=float), ph.shape)
    out = np.zeros_like(ph)
    for ratio, amp in partials:
        alias_mask = (f * ratio) < SR * 0.45
        out += amp * np.sin(ph * ratio) * alias_mask
    return out


def saw(freq, seconds: float, harmonics: int = 40) -> np.ndarray:
    """Band-limited sawtooth (additive)."""
    return additive(freq, seconds, [(k, 1.0 / k) for k in range(1, harmonics + 1)]) * (2 / np.pi)


def square(freq, seconds: float, harmonics: int = 25) -> np.ndarray:
    """Band-limited square (odd harmonics)."""
    return additive(freq, seconds, [(k, 1.0 / k) for k in range(1, 2 * harmonics, 2)]) * (4 / np.pi)


# ---------------------------------------------------------------- noise

def white(rng: np.random.Generator, seconds: float) -> np.ndarray:
    return rng.standard_normal(n_samples(seconds))


def colored(rng: np.random.Generator, seconds: float, slope_db_per_oct: float) -> np.ndarray:
    """Noise with a spectral tilt (-3 = pink, -6 = brown), normalized to unit RMS."""
    x = white(rng, seconds)
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    f[0] = f[1]
    spec *= (f / 1000.0) ** (slope_db_per_oct / 6.0206)
    y = np.fft.irfft(spec, n=len(x))
    return y / (np.sqrt(np.mean(y ** 2)) + 1e-12)


def pink(rng: np.random.Generator, seconds: float) -> np.ndarray:
    return colored(rng, seconds, -3.0)


def crackle(rng: np.random.Generator, seconds: float, density_hz: float) -> np.ndarray:
    """Sparse random impulses with random amplitudes (sizzle / fire pops)."""
    n = n_samples(seconds)
    hits = rng.random(n) < density_hz / SR
    return hits * rng.uniform(-1.0, 1.0, n)


# ---------------------------------------------------------------- envelopes

def env_ad(seconds: float, attack: float, decay_curve: float = 4.0) -> np.ndarray:
    """Linear attack then exponential-ish decay reaching ~0 at the end."""
    n = n_samples(seconds)
    a = min(n, max(1, n_samples(attack)))
    up = np.linspace(0.0, 1.0, a, endpoint=False)
    d = np.linspace(0.0, 1.0, n - a)
    down = np.exp(-decay_curve * d) * (1.0 - d)
    return np.concatenate([up, down])


def env_adsr(seconds: float, a: float, d: float, s: float, r: float) -> np.ndarray:
    n = n_samples(seconds)
    na, nd, nr = n_samples(a), n_samples(d), n_samples(r)
    ns = max(0, n - na - nd - nr)
    parts = [
        np.linspace(0, 1, na, endpoint=False),
        np.linspace(1, s, nd, endpoint=False),
        np.full(ns, s),
        np.linspace(s, 0, nr),
    ]
    out = np.concatenate(parts)
    return np.pad(out, (0, max(0, n - len(out))))[:n]


def env_exp(seconds: float, tau: float) -> np.ndarray:
    """Pure exponential decay with time constant tau (seconds)."""
    return np.exp(-t_axis(seconds) / tau)


def fade_edges(x: np.ndarray, fade_in: float = 0.002, fade_out: float = 0.01) -> np.ndarray:
    y = x.copy()
    ni, no = min(len(y), n_samples(fade_in)), min(len(y), n_samples(fade_out))
    y[:ni] *= np.linspace(0, 1, ni)
    y[len(y) - no:] *= np.linspace(1, 0, no)
    return y


# ---------------------------------------------------------------- filters

def svf(x: np.ndarray, cutoff, q: float = 0.707, mode: str = "lp") -> np.ndarray:
    """TPT state-variable filter; `cutoff` may be a scalar or a per-sample array.

    mode: "lp", "hp", "bp" (unity peak gain) or "notch".
    """
    n = len(x)
    fc = np.broadcast_to(np.asarray(cutoff, dtype=float), (n,))
    g_arr = np.tan(np.pi * np.clip(fc, 10.0, SR * 0.45) / SR)
    k = 1.0 / q
    a1_arr = 1.0 / (1.0 + g_arr * (g_arr + k))
    out = np.empty(n)
    ic1 = ic2 = 0.0
    xs = x.tolist()
    gs = g_arr.tolist()
    a1s = a1_arr.tolist()
    for i in range(n):
        g = gs[i]
        a1 = a1s[i]
        v3 = xs[i] - ic2
        v1 = a1 * ic1 + g * a1 * v3
        v2 = ic2 + g * v1
        ic1 = 2.0 * v1 - ic1
        ic2 = 2.0 * v2 - ic2
        if mode == "lp":
            out[i] = v2
        elif mode == "bp":
            out[i] = k * v1
        elif mode == "hp":
            out[i] = xs[i] - k * v1 - v2
        else:
            out[i] = xs[i] - k * v1
    return out


def fft_filter(x: np.ndarray, gain_fn) -> np.ndarray:
    """Static zero-phase filter: multiplies the spectrum by gain_fn(freqs)."""
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(spec * gain_fn(f), n=len(x))


def band(lo: float, hi: float, order: float = 2.0):
    """Gain function for fft_filter: smooth band-pass between lo and hi."""
    def fn(f: np.ndarray) -> np.ndarray:
        f = np.maximum(f, 1.0)
        hp = 1.0 / np.sqrt(1.0 + (lo / f) ** (2 * order))
        lp = 1.0 / np.sqrt(1.0 + (f / hi) ** (2 * order))
        return hp * lp
    return fn


def dc_block(x: np.ndarray, cutoff: float = 20.0) -> np.ndarray:
    return fft_filter(x - np.mean(x), lambda f: 1.0 / np.sqrt(1.0 + (cutoff / np.maximum(f, 0.1)) ** 4))


def soft_clip(x: np.ndarray, drive: float = 1.0) -> np.ndarray:
    return np.tanh(x * drive) / math.tanh(drive)


# ---------------------------------------------------------------- space

def reverb(x: np.ndarray, rng: np.random.Generator, seconds: float = 0.9, wet: float = 0.18,
           damping_hz: float = 5000.0, predelay: float = 0.012) -> np.ndarray:
    """Convolution with a synthetic room tail (decaying, darkening noise)."""
    t = t_axis(seconds)
    tail = rng.standard_normal(len(t)) * np.exp(-6.9 * t / seconds)
    # Darken the tail over time: blend a low-passed copy in progressively.
    dark = fft_filter(tail, lambda f: 1.0 / np.sqrt(1.0 + (f / damping_hz) ** 2))
    w = np.clip(t / seconds * 1.5, 0, 1)
    ir = (1 - w) * tail + w * dark
    ir = np.concatenate([np.zeros(n_samples(predelay)), ir])
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-12
    n = len(x) + len(ir) - 1
    size = 1 << (n - 1).bit_length()
    wet_sig = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)[:n]
    dry = np.pad(x, (0, n - len(x)))
    return dry * (1 - wet * 0.5) + wet_sig * wet


def loop_crossfade(x: np.ndarray, loop_seconds: float) -> np.ndarray:
    """Makes a seamless loop of length loop_seconds from a longer render.

    The tail beyond the loop is equal-power crossfaded into the head.
    """
    n = n_samples(loop_seconds)
    xf = len(x) - n
    assert xf > 0, "render must be longer than the loop"
    out = x[:n].copy()
    w = np.linspace(0.0, 1.0, xf)
    out[:xf] = x[:xf] * np.sin(w * np.pi / 2) + x[n:] * np.cos(w * np.pi / 2)
    return out
