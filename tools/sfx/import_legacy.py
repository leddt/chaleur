#!/usr/bin/env python3
"""Imports the v1 recordings that beat a synth (see README.md) as mastered mono WAVs.

Reads the v1 MP3s (read-only) and needs ffmpeg for decoding only:
    python3 tools/sfx/import_legacy.py [--src /home/david/code/heat/game/assets/sfx]
"""
from __future__ import annotations

import argparse
import os
import subprocess

import numpy as np

import dsp
from analysis import write_wav
from mastering import master

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_DIR = os.path.join(ROOT, "game", "assets", "sfx")
DEFAULT_SRC = "/home/david/code/heat/game/assets/sfx"

# cue -> (v1 file, start s, end s, fade-out s)
LEGACY = {
    "car_move": ("engine.mp3", 0.0, 2.6, 0.6),
    "spin_out": ("spinout.mp3", 0.05, 2.9, 0.7),
    "podium": ("podium.mp3", 0.0, 7.0, 1.8),
}


def decode(path: str) -> np.ndarray:
    raw = subprocess.run(
        ["ffmpeg", "-v", "quiet", "-i", path, "-f", "f32le", "-ac", "1", "-ar", str(dsp.SR), "-"],
        capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).astype(np.float64)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--src", default=DEFAULT_SRC)
    args = parser.parse_args()
    os.makedirs(OUT_DIR, exist_ok=True)
    for cue, (file, start, end, fade) in LEGACY.items():
        x = decode(os.path.join(args.src, file))
        x = x[int(start * dsp.SR):int(end * dsp.SR)]
        x = dsp.fade_edges(x, 0.005, fade)
        write_wav(os.path.join(OUT_DIR, cue + ".wav"), master(cue, x))
        print("imported", cue, "from", file)


if __name__ == "__main__":
    main()
