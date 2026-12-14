#!/usr/bin/env python3
"""Measures music stem loudness and prints the trim_db that matches each stem to TARGET.

Gated integrated loudness (400 ms blocks, -70 LUFS absolute and -10 LU relative gates).
Needs ffmpeg to decode the Ogg files.
    python3 tools/sfx/measure_stems.py [--stereo] [stem.ogg ...]

Default (coop.tres, third-party loops): mono downmix and the approximate K-weighting
of analysis.k_weight. Copy the printed trims into game/audio/music/coop.tres.
--stereo (synthesized songs, used by tools/music/song_tres.py): BS.1770 proper, per
channel power summed, exact K-weighting biquads. It is the meter tools/music/render.py
masters every stem with (-18 LUFS), so the trims come out near 0 dB. The mono reading
undercounts wide stems by 1-5 dB (the side signal cancels), which would push trims up.
"""
from __future__ import annotations

import glob
import os
import subprocess
import sys

import numpy as np

import dsp
from analysis import k_weight, k_weight_exact

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
# Every stem is trimmed to this loudness so the mix levels in the song resource mean
# what they say.
TARGET_LUFS = -18.0


def integrated_lufs(x: np.ndarray, weighted: bool = False, circular: bool = False) -> float:
    """x: (n,) mono or (channels, n); channel powers are summed (BS.1770). circular:
    x is a seamless loop (the --stereo meter, like tools/music/analysis.integrated)."""
    y = np.atleast_2d(x if weighted else k_weight(x))
    p = np.sum(y ** 2, axis=0)
    if circular:   # a loop: blocks straddling the seam count too
        p = np.concatenate([p, p[:int(0.4 * dsp.SR)]])
    block, hop = int(0.4 * dsp.SR), int(0.1 * dsp.SR)
    c = np.concatenate([[0.0], np.cumsum(p)])
    starts = np.arange(0, len(p) - block, hop)
    ms = (c[starts + block] - c[starts]) / block
    ms = ms[ms > 10 ** (-70 / 10)]
    ms = ms[ms > np.mean(ms) * 10 ** (-10 / 10)]
    return float(-0.691 + 10 * np.log10(np.mean(ms)))


def decode(path: str, channels: int = 1) -> np.ndarray:
    raw = subprocess.run(
        ["ffmpeg", "-v", "quiet", "-i", path, "-f", "f32le", "-ac", str(channels), "-ar", str(dsp.SR), "-"],
        capture_output=True, check=True).stdout
    x = np.frombuffer(raw, dtype=np.float32).astype(np.float64)
    return x if channels == 1 else x.reshape(-1, channels).T


def measure(path: str, stereo: bool) -> float:
    if stereo:
        return integrated_lufs(k_weight_exact(decode(path, 2)), weighted=True, circular=True)
    return integrated_lufs(decode(path))


def main() -> None:
    args = sys.argv[1:]
    stereo = "--stereo" in args
    paths = [a for a in args if a != "--stereo"]
    paths = paths or sorted(glob.glob(os.path.join(ROOT, "game", "assets", "music", "coop", "*.ogg")))
    for path in paths:
        lufs = measure(path, stereo)
        print("%-20s %6.1f LUFS  trim_db = %.1f" % (os.path.basename(path), lufs, TARGET_LUFS - lufs))


if __name__ == "__main__":
    main()
