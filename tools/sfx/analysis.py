"""Loudness and sanity metrics for rendered cues (numpy only)."""
from __future__ import annotations

import wave

import numpy as np

from dsp import SR


def k_weight(x: np.ndarray) -> np.ndarray:
    """Approximate ITU-R BS.1770 K-weighting (high-pass ~60 Hz + +4 dB shelf above ~1.5 kHz)."""
    spec = np.fft.rfft(x)
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / SR), 0.1)
    hp = 1.0 / np.sqrt(1.0 + (60.0 / f) ** 4)
    shelf = 1.0 + (10 ** (4 / 20) - 1.0) / (1.0 + (1500.0 / f) ** 2)
    return np.fft.irfft(spec * hp * shelf, n=len(x))


def _biquad_power(b, a, f: np.ndarray) -> np.ndarray:
    """|H(e^jw)|^2 of a digital biquad at frequencies f (Hz)."""
    z = np.exp(-2j * np.pi * f / SR)
    return np.abs(np.polyval(b[::-1], z) / np.polyval(a[::-1], z)) ** 2


def k_weight_exact(x: np.ndarray) -> np.ndarray:
    """ITU-R BS.1770 K-weighting with the standard's two biquads (shelf + RLB high-pass),
    applied as their exact magnitude response in the frequency domain (circular: right
    for loops, and loudness only depends on the magnitude). Same meter as
    tools/music/analysis.py, which masters the synthesized stems."""
    G, Q, fc = 3.99984385397, 0.7071752369554193, 1681.9744509555319
    K = np.tan(np.pi * fc / SR)
    vh, vb = 10 ** (G / 20), 10 ** (G / 40)
    a0 = 1 + K / Q + K * K
    b1 = np.array([vh + vb * K / Q + K * K, 2 * (K * K - vh), vh - vb * K / Q + K * K]) / a0
    a1 = np.array([1, 2 * (K * K - 1) / a0, (1 - K / Q + K * K) / a0])
    fc2, Q2 = 38.13547087613982, 0.5003270373253953
    K2 = np.tan(np.pi * fc2 / SR)
    a02 = 1 + K2 / Q2 + K2 * K2
    b2 = np.array([1.0, -2.0, 1.0])
    a2 = np.array([1, 2 * (K2 * K2 - 1) / a02, (1 - K2 / Q2 + K2 * K2) / a02])
    f = np.fft.rfftfreq(x.shape[-1], 1 / SR)
    gain = np.sqrt(_biquad_power(b1, a1, f) * _biquad_power(b2, a2, f))
    return np.fft.irfft(np.fft.rfft(x, axis=-1) * gain, n=x.shape[-1], axis=-1)


def momentary_max_lufs(x: np.ndarray, window: float = 0.1) -> float:
    """Loudest short window (dB, LUFS-like). Matches perceived loudness of short one-shots
    better than integrated loudness, which short cues dilute with silence."""
    y = k_weight(x)
    w = max(1, int(window * SR))
    if len(y) <= w:
        return -0.691 + 10 * np.log10(np.mean(y ** 2) + 1e-12)
    c = np.concatenate([[0.0], np.cumsum(y ** 2)])
    ms = (c[w:] - c[:-w]) / w
    return float(-0.691 + 10 * np.log10(np.max(ms) + 1e-12))


def peak_db(x: np.ndarray) -> float:
    return float(20 * np.log10(np.max(np.abs(x)) + 1e-12))


def rms_db(x: np.ndarray) -> float:
    return float(20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-12))


def seam_jump_db(x: np.ndarray) -> float:
    """For loops: |last - first| sample step relative to the signal's typical step (dB).
    ~0 dB or below means the wrap point is indistinguishable from any other sample."""
    typical = np.sqrt(np.mean(np.diff(x) ** 2)) + 1e-12
    return float(20 * np.log10(abs(x[0] - x[-1]) / typical + 1e-12))


def seam_rms_ratio_db(x: np.ndarray, window: float = 0.25) -> float:
    """For loops: RMS of the last window vs the first window (dB)."""
    w = int(window * SR)
    return rms_db(x[-w:]) - rms_db(x[:w])


def read_wav(path: str) -> np.ndarray:
    with wave.open(path, "rb") as f:
        assert f.getsampwidth() == 2 and f.getframerate() == SR, path
        data = np.frombuffer(f.readframes(f.getnframes()), dtype="<i2").astype(np.float64) / 32768.0
        if f.getnchannels() > 1:
            data = data.reshape(-1, f.getnchannels()).mean(axis=1)
    return data


def write_wav(path: str, x: np.ndarray) -> None:
    pcm = np.clip(np.round(x * 32767.0), -32768, 32767).astype("<i2")
    with wave.open(path, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes(pcm.tobytes())


def report_row(name: str, x: np.ndarray, loop: bool) -> dict:
    clipped = int(np.sum(np.abs(x) >= 32767 / 32768))
    row = {
        "name": name,
        "dur": len(x) / SR,
        "peak": peak_db(x),
        "rms": rms_db(x),
        "mlufs": momentary_max_lufs(x),
        "dc": float(np.mean(x)),
        "clipped": clipped,
        "seam": "",
    }
    if loop:
        row["seam"] = "step %+.1f dB, rms %+.1f dB" % (seam_jump_db(x), seam_rms_ratio_db(x))
    return row
