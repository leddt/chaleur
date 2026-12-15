"""Loudness and character metrics for stems and mixes ((2, n) or (n,) float arrays).

K-weighting follows ITU-R BS.1770 (shelf + RLB high-pass biquads, designed for any
sample rate, the pyloudnorm formulation). Loudness values are LUFS-like
(integrated: 400 ms blocks, -70 LUFS absolute and -10 LU relative gates).
"""
from __future__ import annotations

import numpy as np
from scipy.signal import lfilter, resample_poly

from recur import SR


def _kw_coeffs(sr: int = SR):
    # Stage 1: high-shelf (+4 dB, ~1.68 kHz); stage 2: RLB high-pass (~38 Hz).
    G, Q, fc = 3.99984385397, 0.7071752369554193, 1681.9744509555319
    K = np.tan(np.pi * fc / sr)
    Vh, Vb = 10 ** (G / 20), 10 ** (G / 40)
    a0 = 1 + K / Q + K * K
    b1 = np.array([Vh + Vb * K / Q + K * K, 2 * (K * K - Vh), Vh - Vb * K / Q + K * K]) / a0
    a1 = np.array([1, 2 * (K * K - 1) / a0, (1 - K / Q + K * K) / a0])
    fc2, Q2 = 38.13547087613982, 0.5003270373253953
    K2 = np.tan(np.pi * fc2 / sr)
    a02 = 1 + K2 / Q2 + K2 * K2
    b2 = np.array([1.0, -2.0, 1.0])
    a2 = np.array([1, 2 * (K2 * K2 - 1) / a02, (1 - K2 / Q2 + K2 * K2) / a02])
    return (b1, a1), (b2, a2)


def _chans(x: np.ndarray) -> np.ndarray:
    return np.atleast_2d(np.asarray(x, dtype=np.float64))


def k_weight(x: np.ndarray) -> np.ndarray:
    (b1, a1), (b2, a2) = _kw_coeffs()
    return lfilter(b2, a2, lfilter(b1, a1, _chans(x), axis=-1), axis=-1)


def _block_ms(y: np.ndarray, win: float, hop: float, loop: bool) -> np.ndarray:
    """Mean-square (summed over channels) per window; loops are analysed circularly."""
    w, h = int(win * SR), int(hop * SR)
    p = np.sum(y ** 2, axis=0)
    if loop:
        p = np.concatenate([p, p[:w]])
    c = np.concatenate([[0.0], np.cumsum(p)])
    starts = np.arange(0, max(1, len(p) - w + 1 if not loop else len(p) - w), h)
    if len(p) < w:
        return np.array([np.mean(p)])
    return (c[starts + w] - c[starts]) / w


def _lufs(ms) -> np.ndarray:
    return -0.691 + 10 * np.log10(np.maximum(ms, 1e-12))


def integrated(x: np.ndarray, loop: bool = True) -> float:
    ms = _block_ms(k_weight(x), 0.4, 0.1, loop)
    ms = ms[_lufs(ms) > -70]
    if not len(ms):
        return -70.0
    ms = ms[_lufs(ms) > _lufs(np.mean(ms)) - 10]
    return float(_lufs(np.mean(ms)))


def short_term(x: np.ndarray, loop: bool = True, hop: float = 0.1) -> np.ndarray:
    """3 s short-term loudness series (LUFS-like)."""
    return _lufs(_block_ms(k_weight(x), 3.0, hop, loop))


def momentary(x: np.ndarray, loop: bool = True, hop: float = 0.05) -> np.ndarray:
    return _lufs(_block_ms(k_weight(x), 0.4, hop, loop))


def peak_db(x: np.ndarray) -> float:
    return float(20 * np.log10(np.max(np.abs(x)) + 1e-12))


def true_peak_db(x: np.ndarray) -> float:
    """4x oversampled peak (inter-sample overs)."""
    return float(20 * np.log10(np.max(np.abs(resample_poly(_chans(x), 4, 1, axis=-1))) + 1e-12))


def rms_db(x: np.ndarray) -> float:
    return float(10 * np.log10(np.mean(_chans(x) ** 2) + 1e-24))


def spectrum_stats(x: np.ndarray) -> dict:
    """Spectral centroid (Hz) and energy share per band (%)."""
    m = _chans(x).mean(axis=0)
    seg = 8192
    nseg = max(1, len(m) // seg)
    win = np.hanning(seg)
    acc = np.zeros(seg // 2 + 1)
    for i in range(nseg):
        s = m[i * seg:(i + 1) * seg]
        if len(s) < seg:
            s = np.pad(s, (0, seg - len(s)))
        acc += np.abs(np.fft.rfft(s * win)) ** 2
    f = np.fft.rfftfreq(seg, 1 / SR)
    tot = acc.sum() + 1e-24
    bands = {"sub<60": (0, 60), "low<250": (60, 250), "mid<2k": (250, 2000),
             "high<8k": (2000, 8000), "air": (8000, SR / 2)}
    out = {"centroid_hz": float(np.sum(f * np.sqrt(acc)) / (np.sum(np.sqrt(acc)) + 1e-12))}
    for k, (lo, hi) in bands.items():
        out[k] = float(100 * acc[(f >= lo) & (f < hi)].sum() / tot)
    return out


def onsets(x: np.ndarray, hop: int = 512) -> np.ndarray:
    """Onset times (s) from half-wave rectified log-spectral flux with an adaptive
    (median + margin) threshold and peak picking."""
    m = _chans(x).mean(axis=0)
    nfft = 2048
    nfr = max(1, (len(m) - nfft) // hop)
    idx = np.arange(nfft)[None, :] + hop * np.arange(nfr)[:, None]
    spec = np.log1p(100 * np.abs(np.fft.rfft(m[idx] * np.hanning(nfft), axis=1)))
    flux = np.maximum(np.diff(spec, axis=0), 0).sum(axis=1)
    if len(flux) < 3:
        return np.array([])
    k = 8
    pad = np.pad(flux, k, mode="edge")
    med = np.array([np.median(pad[i:i + 2 * k + 1]) for i in range(len(flux))])
    thr = med + 0.3 * np.std(flux) + 1e-9
    peaks = [i for i in range(1, len(flux) - 1)
             if flux[i] > thr[i] and flux[i] >= flux[i - 1] and flux[i] > flux[i + 1]]
    return (np.array(peaks) + 1) * hop / SR


def seam(x: np.ndarray, bar_samples: int | None = None) -> dict:
    """Loop seam check. step_db: |first - last| sample step vs the RMS of all steps
    (<= ~+6 dB is inaudible). click_db: high-passed energy in 3 ms around the seam vs a
    reference: with bar_samples, the loudest of the loop's own internal bar lines (a hit
    on beat 1 is normal; > ~+3 dB means the seam stands out from every other bar line);
    without, the median of all 6 ms blocks (> ~+10 dB: a click OR a real hit, check the
    PNG; sparse stems read high)."""
    c = _chans(x)
    d = np.diff(c, axis=-1)
    typical = np.sqrt(np.mean(d ** 2)) + 1e-12
    step = np.max(np.abs(c[:, 0] - c[:, -1]))
    w = int(0.003 * SR)
    whole = lfilter([1, -1], [1, -0.9], np.concatenate([c[:, -8 * w:], c], axis=-1), axis=-1)[:, 8 * w:]
    hpf = lfilter([1, -1], [1, -0.9], np.concatenate([c[:, -4 * w:], c[:, :4 * w]], axis=-1), axis=-1)
    e_seam = np.mean(hpf[:, 3 * w:5 * w] ** 2)
    n = c.shape[1]
    if bar_samples and n // bar_samples >= 2:
        lines = [k * bar_samples for k in range(1, n // bar_samples)]
        ref = max(np.mean(whole[:, i - w:i + w] ** 2) for i in lines) + 1e-24
    else:
        nb = n // (2 * w)
        blocks = np.mean(whole[:, :nb * 2 * w].reshape(c.shape[0], nb, 2 * w) ** 2, axis=(0, 2))
        ref = np.median(blocks) + 1e-24
    return {"step_db": float(20 * np.log10(step / typical + 1e-12)),
            "click_db": float(10 * np.log10(e_seam / ref + 1e-24))}


def stereo(x: np.ndarray) -> dict:
    c = _chans(x)
    if c.shape[0] < 2:
        return {"corr": 1.0, "side_db": -120.0}
    l, r = c[0], c[1]
    corr = float(np.sum(l * r) / (np.sqrt(np.sum(l * l) * np.sum(r * r)) + 1e-24))
    mid, side = (l + r) / 2, (l - r) / 2
    return {"corr": corr, "side_db": float(10 * np.log10((np.mean(side ** 2) + 1e-24) / (np.mean(mid ** 2) + 1e-24)))}


def report(x: np.ndarray, loop: bool = True, bpm: float | None = None, beats_per_bar: int = 4) -> dict:
    """All metrics for one signal."""
    st = short_term(x, loop)
    ons = onsets(x)
    dur = _chans(x).shape[1] / SR
    r = {"dur_s": dur, "lufs_i": integrated(x, loop), "lufs_st_max": float(st.max()),
         "lufs_st_min": float(st.min()), "lra": float(np.percentile(st, 95) - np.percentile(st, 10)),
         "peak_db": peak_db(x), "tp_db": true_peak_db(x), "rms_db": rms_db(x)}
    r["crest_db"] = r["peak_db"] - r["rms_db"]
    r["onsets_per_s"] = len(ons) / dur
    r.update(spectrum_stats(x))
    r.update(stereo(x))
    if loop:
        bar = int(round(60.0 / bpm * beats_per_bar * SR)) if bpm else None
        r.update(seam(x, bar))
    if bpm:
        bars = dur / (60.0 / bpm * beats_per_bar)
        r["bars"] = bars
        r["whole_bars"] = abs(bars - round(bars)) < 0.002
    return r


def mix(stems: dict[str, np.ndarray], levels: dict[str, float], trims_db: dict | None = None) -> np.ndarray:
    """Sum of stems at linear levels (as the game's DynamicMusicMix does) with optional
    per-stem trim_db."""
    trims_db = trims_db or {}
    out = None
    for k, x in stems.items():
        g = float(levels.get(k, 0.0)) * 10 ** (trims_db.get(k, 0.0) / 20)
        out = x * g if out is None else out + x * g
    return out
