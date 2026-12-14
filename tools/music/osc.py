"""Anti-aliased oscillators, noise and envelopes (mono float64 numpy arrays).

`freq` arguments accept a scalar or a per-sample array (glide, vibrato, pitch
envelopes). Saw/square/pulse use polyBLEP so high notes do not alias; sines and
FM are naturally clean below Nyquist. Randomness comes from an explicit numpy
Generator so renders stay deterministic.
"""
from __future__ import annotations

import numpy as np

from recur import SR

try:
    from scipy.signal import resample_poly
except ImportError:
    resample_poly = None


def n_of(seconds: float) -> int:
    return max(1, int(round(seconds * SR)))


def t_axis(seconds: float) -> np.ndarray:
    return np.arange(n_of(seconds)) / SR


def _freq(freq, n: int) -> np.ndarray:
    return np.broadcast_to(np.asarray(freq, dtype=np.float64), (n,))


def phase(freq, seconds: float, start: float = 0.0) -> np.ndarray:
    """Normalized phase in [0, 1) driven by a (possibly varying) frequency."""
    n = n_of(seconds)
    f = _freq(freq, n)
    ph = start + np.concatenate([[0.0], np.cumsum(f[:-1])]) / SR
    return ph - np.floor(ph)


def _blep(t: np.ndarray, dt: np.ndarray) -> np.ndarray:
    out = np.zeros_like(t)
    dt = np.maximum(dt, 1e-9)
    lo = t < dt
    x = t[lo] / dt[lo]
    out[lo] = x + x - x * x - 1.0
    hi = t > 1.0 - dt
    x = (t[hi] - 1.0) / dt[hi]
    out[hi] = x * x + x + x + 1.0
    return out


# PolyBLEP alone leaves ~-35 dB of aliasing on a 440 Hz saw; running it at 2x and
# decimating (scipy polyphase low-pass) pushes that well below audibility.
OVERSAMPLE = 2 if resample_poly is not None else 1


def _blep_osc(freq, seconds: float, start: float, duty=None) -> np.ndarray:
    n = n_of(seconds)
    k = OVERSAMPLE
    f = _freq(freq, n)
    inc = (np.repeat(f, k) if k > 1 else f) / (SR * k)
    ph = start + np.concatenate([[0.0], np.cumsum(inc[:-1])])
    t = ph - np.floor(ph)
    dt = np.abs(inc)
    y = 2.0 * t - 1.0 - _blep(t, dt)
    if duty is not None:
        d = np.clip(_freq(duty, n), 0.05, 0.95)
        t2 = t + (np.repeat(d, k) if k > 1 else d)
        t2 -= np.floor(t2)
        y = y - (2.0 * t2 - 1.0 - _blep(t2, dt))
    if k > 1:
        y = resample_poly(y, 1, k)[:n]
    return y


def saw(freq, seconds: float, start: float = 0.0) -> np.ndarray:
    """Anti-aliased (2x oversampled polyBLEP) sawtooth, -1..1 (rising)."""
    return _blep_osc(freq, seconds, start)


def pulse(freq, seconds: float, duty=0.5, start: float = 0.0) -> np.ndarray:
    """Anti-aliased pulse; duty (0.05..0.95) may be an array for PWM. 0.5 = square."""
    return _blep_osc(freq, seconds, start, duty)


def square(freq, seconds: float, start: float = 0.0) -> np.ndarray:
    return pulse(freq, seconds, 0.5, start)


def triangle(freq, seconds: float, start: float = 0.0) -> np.ndarray:
    """Triangle (harmonics fall at 12 dB/oct, aliasing is negligible)."""
    t = phase(freq, seconds, start)
    return 1.0 - 4.0 * np.abs(t - 0.5)


def sine(freq, seconds: float, start: float = 0.0) -> np.ndarray:
    return np.sin(2 * np.pi * phase(freq, seconds, start))


def fm(freq, seconds: float, ratio: float = 1.0, index=1.0, feedback: float = 0.0) -> np.ndarray:
    """Two-operator FM (phase modulation). `index` may be an envelope array.
    `feedback` adds a little self-modulation on the modulator (brighter, grittier)."""
    n = n_of(seconds)
    pc = phase(freq, seconds)
    pm = phase(_freq(freq, n) * ratio, seconds)
    mod = np.sin(2 * np.pi * pm)
    if feedback:
        mod = np.sin(2 * np.pi * pm + feedback * mod)
    return np.sin(2 * np.pi * pc + _freq(index, n) * mod)


def supersaw(freq, seconds: float, rng: np.random.Generator, voices: int = 7,
             detune_cents: float = 18.0, stereo: bool = True) -> np.ndarray:
    """Detuned saw stack with random start phases. Returns (2, n) if stereo else (n,)."""
    n = n_of(seconds)
    f = _freq(freq, n)
    offs = np.linspace(-1.0, 1.0, voices)
    out = np.zeros((2, n))
    for i, o in enumerate(offs):
        ratio = 2 ** (o * detune_cents / 1200.0)
        s = saw(f * ratio, seconds, start=rng.random())
        amp = 1.0 if o == 0 else 0.75
        pan = 0.5 + 0.45 * o * (1 if i % 2 else -1)
        out[0] += s * amp * np.sqrt(1 - pan)
        out[1] += s * amp * np.sqrt(pan)
    out /= np.sqrt(voices)
    return out if stereo else out.mean(axis=0)


def vibrato(freq, seconds: float, rate: float = 5.5, depth_cents: float = 20.0,
            delay: float = 0.15, rng: np.random.Generator | None = None) -> np.ndarray:
    """Frequency array with a delayed, fading-in vibrato (plus slight rate drift)."""
    n = n_of(seconds)
    t = np.arange(n) / SR
    fade = np.clip((t - delay) / 0.25, 0.0, 1.0)
    ph0 = rng.random() if rng is not None else 0.0
    wob = np.sin(2 * np.pi * (rate * t + 0.15 * np.sin(2 * np.pi * 0.7 * t) + ph0))
    return _freq(freq, n) * 2 ** (fade * wob * depth_cents / 1200.0)


def glide(f_from: float, f_to: float, seconds: float, glide_s: float = 0.06) -> np.ndarray:
    """Exponential portamento from f_from to f_to over glide_s, then hold."""
    n = n_of(seconds)
    t = np.arange(n) / SR
    k = np.exp(-t / max(glide_s / 3.0, 1e-4))
    return f_to * (f_from / f_to) ** k


# ---------------------------------------------------------------- noise

def white(rng: np.random.Generator, seconds: float) -> np.ndarray:
    return rng.standard_normal(n_of(seconds))


def colored(rng: np.random.Generator, seconds: float, slope_db_oct: float = -3.0) -> np.ndarray:
    """Tilted noise (-3 pink, -6 brown), unit RMS."""
    x = white(rng, seconds)
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    f[0] = f[1] if len(f) > 1 else 1.0
    spec *= (f / 1000.0) ** (slope_db_oct / 6.0206)
    y = np.fft.irfft(spec, n=len(x))
    return y / (np.sqrt(np.mean(y ** 2)) + 1e-12)


# ---------------------------------------------------------------- envelopes

def adsr(gate: float, a: float = 0.005, d: float = 0.1, s: float = 0.7, r: float = 0.1,
         curve: float = 4.0) -> np.ndarray:
    """ADSR of length gate + r. Exponential-shaped decay and release (`curve` = steepness);
    release starts from the level reached at gate time, so short notes do not click."""
    ng, nr = n_of(gate), n_of(r)
    t = np.arange(ng) / SR
    a = max(a, 1e-4)
    att = np.clip(t / a, 0.0, 1.0)
    dec_t = np.clip((t - a) / max(d, 1e-4), 0.0, 1.0)
    dec = s + (1.0 - s) * (np.exp(-curve * dec_t) - np.exp(-curve)) / (1 - np.exp(-curve))
    body = np.where(t < a, att, dec)
    level = body[-1]
    rt = np.arange(nr) / max(nr, 1)
    rel = level * (np.exp(-curve * rt) - np.exp(-curve)) / (1 - np.exp(-curve))
    return np.concatenate([body, rel])


def perc(seconds: float, tau: float, attack: float = 0.001) -> np.ndarray:
    """Percussive envelope: short linear attack, exponential decay (time constant tau),
    forced to 0 at the end."""
    n = n_of(seconds)
    t = np.arange(n) / SR
    env = np.minimum(t / max(attack, 1e-5), 1.0) * np.exp(-t / max(tau, 1e-5))
    tail = min(n, n_of(0.004))
    env[n - tail:] *= np.linspace(1.0, 0.0, tail)
    return env


def fit(x: np.ndarray, n: int) -> np.ndarray:
    """Pads with zeros or truncates the last axis to n samples."""
    if x.shape[-1] >= n:
        return x[..., :n]
    pad = [(0, 0)] * (x.ndim - 1) + [(0, n - x.shape[-1])]
    return np.pad(x, pad)
