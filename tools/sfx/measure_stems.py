#!/usr/bin/env python3
"""Measures music stem loudness and prints the trim_db that matches each stem to TARGET.

Gated integrated loudness (BS.1770-style approximation, 400 ms blocks, -70 LUFS
absolute and -10 LU relative gates). Needs ffmpeg to decode the Ogg files.
    python3 tools/sfx/measure_stems.py [stem.ogg ...]
Copy the printed trims into game/audio/music/coop.tres.
"""
from __future__ import annotations

import glob
import os
import subprocess
import sys

import numpy as np

import dsp
from analysis import k_weight

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
# Every stem is trimmed to this loudness so the mix levels in the song resource mean
# what they say. -18 is below the quietest stem, so every trim attenuates.
TARGET_LUFS = -18.0


def integrated_lufs(x: np.ndarray) -> float:
    y = k_weight(x)
    block, hop = int(0.4 * dsp.SR), int(0.1 * dsp.SR)
    ms = np.array([np.mean(y[i:i + block] ** 2) for i in range(0, len(y) - block, hop)])
    ms = ms[ms > 10 ** (-70 / 10)]
    ms = ms[ms > np.mean(ms) * 10 ** (-10 / 10)]
    return float(-0.691 + 10 * np.log10(np.mean(ms)))


def decode(path: str) -> np.ndarray:
    raw = subprocess.run(
        ["ffmpeg", "-v", "quiet", "-i", path, "-f", "f32le", "-ac", "1", "-ar", str(dsp.SR), "-"],
        capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).astype(np.float64)


def main() -> None:
    paths = sys.argv[1:] or sorted(glob.glob(os.path.join(ROOT, "game", "assets", "music", "coop", "*.ogg")))
    for path in paths:
        lufs = integrated_lufs(decode(path))
        print("%-20s %6.1f LUFS  trim_db = %.1f" % (os.path.basename(path), lufs, TARGET_LUFS - lufs))


if __name__ == "__main__":
    main()
