"""Fast linear recurrences in pure numpy (the hot path of every filter).

A recursive filter is a linear recurrence on a small state vector:
    s[n+1] = A[n] @ s[n] + u[n]
It cannot be vectorized sample by sample, but it can be split into blocks:
each block is first run from a zero state (vectorized across all blocks at
once, looping over the L positions inside a block), then the block start
states are chained (a short Python loop over blocks), then corrected. With
L ~ sqrt(N) both loops are ~1700 iterations for a 60 s render, i.e. ~0.1 s
instead of ~3 s for a per-sample Python loop. Exact (no approximation).
"""
from __future__ import annotations

import math

import numpy as np

try:
    from scipy.signal import lfilter
except ImportError:          # numpy-only fallback: everything still works, slower
    lfilter = None

SR = 44100


def _blocks(n: int) -> tuple[int, int]:
    length = max(16, int(math.sqrt(n)))
    return length, -(-n // length)


def _shape(arr, n: int, nb: int, length: int) -> np.ndarray:
    """Broadcasts to n samples, zero-pads to nb*length, lays out as (length, nb)."""
    a = np.broadcast_to(np.asarray(arr, dtype=np.float64), (n,))
    pad = np.zeros(nb * length)
    pad[:n] = a
    return np.ascontiguousarray(pad.reshape(nb, length).T)


def scan1(a, u, s0: float = 0.0) -> np.ndarray:
    """s[n+1] = a[n]*s[n] + u[n]; returns s[n+1] for every n (the updated state)."""
    u = np.asarray(u, dtype=np.float64)
    n = len(u)
    length, nb = _blocks(n)
    A, U = _shape(a, n, nb, length), _shape(u, n, nb, length)
    local = np.empty((length, nb))
    prod = np.empty((length, nb))
    s = np.zeros(nb)
    p = np.ones(nb)
    for j in range(length):
        s = A[j] * s + U[j]
        p = A[j] * p
        local[j] = s
        prod[j] = p
    init = np.empty(nb)
    cur = float(s0)
    pe, se = prod[-1].tolist(), local[-1].tolist()
    for b in range(nb):
        init[b] = cur
        cur = pe[b] * cur + se[b]
    out = local + prod * init[None, :]
    return out.T.reshape(-1)[:n]


def scan2(a, b, c, d, u0, u1) -> tuple[np.ndarray, np.ndarray]:
    """2-state recurrence with A = [[a, b], [c, d]] (scalars or per-sample arrays).

    Returns the state BEFORE each step (s[0] = 0), as two arrays.
    """
    u0 = np.asarray(u0, dtype=np.float64)
    n = len(u0)
    length, nb = _blocks(n)
    A, B, C, D = (_shape(v, n, nb, length) for v in (a, b, c, d))
    U0, U1 = _shape(u0, n, nb, length), _shape(u1, n, nb, length)
    S0 = np.empty((length, nb)); S1 = np.empty((length, nb))
    Pa = np.empty((length, nb)); Pb = np.empty((length, nb))
    Pc = np.empty((length, nb)); Pd = np.empty((length, nb))
    s0 = np.zeros(nb); s1 = np.zeros(nb)
    pa = np.ones(nb); pb = np.zeros(nb); pc = np.zeros(nb); pd = np.ones(nb)
    for j in range(length):
        S0[j] = s0; S1[j] = s1
        Pa[j] = pa; Pb[j] = pb; Pc[j] = pc; Pd[j] = pd
        aj, bj, cj, dj = A[j], B[j], C[j], D[j]
        s0, s1 = aj * s0 + bj * s1 + U0[j], cj * s0 + dj * s1 + U1[j]
        pa, pb, pc, pd = aj * pa + bj * pc, aj * pb + bj * pd, cj * pa + dj * pc, cj * pb + dj * pd
    i0 = np.empty(nb); i1 = np.empty(nb)
    x0 = x1 = 0.0
    lpa, lpb, lpc, lpd = pa.tolist(), pb.tolist(), pc.tolist(), pd.tolist()
    ls0, ls1 = s0.tolist(), s1.tolist()
    for k in range(nb):
        i0[k] = x0; i1[k] = x1
        x0, x1 = lpa[k] * x0 + lpb[k] * x1 + ls0[k], lpc[k] * x0 + lpd[k] * x1 + ls1[k]
    o0 = S0 + Pa * i0[None, :] + Pb * i1[None, :]
    o1 = S1 + Pc * i0[None, :] + Pd * i1[None, :]
    return o0.T.reshape(-1)[:n], o1.T.reshape(-1)[:n]


def svf(x: np.ndarray, cutoff, q=0.707, mode: str = "lp") -> np.ndarray:
    """TPT (zero-delay feedback) state-variable filter, Cytomic/Zavalishin form.

    `cutoff` (Hz) and `q` may be scalars or per-sample arrays (smooth modulation
    without zipper noise). mode: lp, hp, bp (unity peak), notch, peak, ap.
    """
    x = np.asarray(x, dtype=np.float64)
    n = len(x)
    if np.ndim(cutoff) == 0 and np.ndim(q) == 0 and lfilter is not None:
        return lfilter(*svf_biquad(float(cutoff), float(q), mode), x)
    fc = np.clip(np.broadcast_to(np.asarray(cutoff, dtype=np.float64), (n,)), 10.0, SR * 0.47)
    g = np.tan(np.pi * fc / SR)
    k = 1.0 / np.maximum(np.broadcast_to(np.asarray(q, dtype=np.float64), (n,)), 0.05)
    a1 = 1.0 / (1.0 + g * (g + k))
    a2 = g * a1
    a3 = g * a2
    # ic1' = (2a1-1) ic1 - 2a2 ic2 + 2a2 x ; ic2' = 2a2 ic1 + (1-2a3) ic2 + 2a3 x
    ic1, ic2 = scan2(2 * a1 - 1, -2 * a2, 2 * a2, 1 - 2 * a3, 2 * a2 * x, 2 * a3 * x)
    v1 = a1 * ic1 - a2 * ic2 + a2 * x          # band
    v2 = a2 * ic1 + (1 - a3) * ic2 + a3 * x    # low
    if mode == "lp":
        return v2
    if mode == "bp":
        return k * v1
    if mode == "hp":
        return x - k * v1 - v2
    if mode == "notch":
        return x - k * v1
    if mode == "peak":
        return x - k * v1 - 2 * v2
    if mode == "ap":
        return x - 2 * k * v1
    raise ValueError(mode)


_SVF_NUM = {"lp": (0, 0, 1), "bp": (0, 1, 0), "hp": (1, 0, 0), "notch": (1, 0, 1),
            "peak": (1, 0, -1), "ap": (1, -1, 1)}


def svf_biquad(cutoff: float, q: float = 0.707, mode: str = "lp") -> tuple[np.ndarray, np.ndarray]:
    """(b, a) of the static TPT SVF: the bilinear transform (prewarped at cutoff) of
    H(s) = N(s) / (s^2 + k s + 1), k = 1/q. Identical response to svf() with constants."""
    g = np.tan(np.pi * np.clip(cutoff, 10.0, SR * 0.47) / SR)
    c, k = 1.0 / g, 1.0 / max(q, 0.05)
    n2, n1, n0 = _SVF_NUM[mode]
    if mode in ("bp", "ap"):
        n1 *= k
    b = np.array([n2 * c * c + n1 * c + n0, 2 * (n0 - n2 * c * c), n2 * c * c - n1 * c + n0])
    a = np.array([c * c + k * c + 1, 2 * (1 - c * c), c * c - k * c + 1])
    return b / a[0], a / a[0]


def onepole(x: np.ndarray, cutoff, mode: str = "lp") -> np.ndarray:
    """One-pole low/high-pass (6 dB/oct), cutoff scalar or per-sample."""
    x = np.asarray(x, dtype=np.float64)
    fc = np.broadcast_to(np.asarray(cutoff, dtype=np.float64), x.shape)
    a = np.exp(-2 * np.pi * np.clip(fc, 1.0, SR * 0.45) / SR)
    if np.ndim(cutoff) == 0 and lfilter is not None:
        a0 = float(a.flat[0])
        lp = lfilter([1 - a0], [1, -a0], x)
    else:
        lp = scan1(a, (1 - a) * x)
    return lp if mode == "lp" else x - lp


def feedback_comb(x: np.ndarray, delay: int, gain: float, damp: float = 0.0) -> np.ndarray:
    """y[n] = x[n] + gain * lp(y[n - delay]), lp = 2-tap average blended by `damp` (0..1).
    Vectorized one delay-length block at a time (Karplus-Strong strings, resonators)."""
    x = np.asarray(x, dtype=np.float64)
    d = max(2, int(delay))
    y = np.zeros(len(x) + d + 1)
    y[d + 1:] = x
    for s in range(d + 1, len(y), d):
        e = min(s + d, len(y))
        prev = y[s - d:e - d]
        prev2 = y[s - d - 1:e - d - 1]
        y[s:e] += gain * ((1 - damp * 0.5) * prev + damp * 0.5 * prev2)
    return y[d + 1:]
