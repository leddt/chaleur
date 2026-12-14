#!/usr/bin/env python3
"""Analyses audio files or a rendered song (never plays anything).

    python3 tools/music/analyze.py FILE... [--bpm 120] [--oneshot] [--png DIR]
    python3 tools/music/analyze.py --song <song> [--mix "drums=1,bass=0.8"] [--png DIR] [--ogg]

FILE: .ogg/.wav/.mp3 (decoded with ffmpeg) or .npy ((2, n) float). Metrics per file:
LUFS-like integrated / short-term max, true peak, crest, loudness range, onset
density, spectral centroid and band shares, stereo correlation, loop seam
(sample step and click energy) and whole-bar length when --bpm is given.
--song reads the stems listed in the song module from its audio output dir (Ogg,
i.e. what the game plays; --npy uses the float masters in build/music/<id>/), then
reports every MIXES context (or just --mix). --png writes one spectrogram per
input plus a stacked overview (labelled), to LOOK at with an image viewer tool.
"""
from __future__ import annotations

import os

import _bootstrap  # noqa: F401  (venv re-exec + sys.path)

HERE = os.path.dirname(os.path.abspath(__file__))

import argparse  # noqa: E402

import numpy as np  # noqa: E402

import analysis  # noqa: E402
import png  # noqa: E402
from master import decode  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(HERE))


def load(path: str) -> np.ndarray:
    if path.endswith(".npy"):
        return np.atleast_2d(np.load(path).astype(np.float64))
    return decode(path)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("files", nargs="*")
    ap.add_argument("--song")
    ap.add_argument("--mix", help='levels like "drums=1,bass=0.8" (default: every MIXES context)')
    ap.add_argument("--npy", action="store_true", help="--song: use float masters, not the Oggs")
    ap.add_argument("--bpm", type=float)
    ap.add_argument("--beats", type=int, default=4)
    ap.add_argument("--oneshot", action="store_true", help="not loops: skip seam, no circular windows")
    ap.add_argument("--png", help="directory for spectrogram PNGs")
    a = ap.parse_args()

    from render import HEADER, fmt_row, load_song
    sigs: dict[str, np.ndarray] = {}
    mixes: dict[str, dict] = {}
    bpm = a.bpm
    if a.song:
        mod = load_song(a.song)
        sid = mod.META["id"]
        bpm = bpm or float(mod.META["bpm"])
        a.beats = int(mod.META.get("beats_per_bar", a.beats))
        scratch = os.path.basename(a.song).startswith("_") or sid.startswith("_")
        rep = os.path.join(ROOT, "build", "music", sid)
        audio = rep if scratch else os.path.join(ROOT, "game", "assets", "music", sid)
        for s in mod.STEMS:
            sigs[s] = load(os.path.join(rep, s + ".npy")) if a.npy else load(os.path.join(audio, s + ".ogg"))
        mixes = dict(mod.MIXES)
    for f in a.files:
        sigs[os.path.splitext(os.path.basename(f))[0]] = load(f)
    if a.mix:
        mixes = {"mix": {k: float(v) for k, v in (kv.split("=") for kv in a.mix.split(","))}}

    loop = not a.oneshot
    print(HEADER)
    for name, x in sigs.items():
        r = analysis.report(x, loop, bpm, a.beats)
        extra = "" if not bpm else ("  bars %.3f%s" % (r["bars"], "" if r["whole_bars"] else " NOT WHOLE"))
        print(fmt_row(name, r) + "  dur %.2f s%s" % (r["dur_s"], extra))
    mixed = {}
    if mixes and sigs:
        n = min(x.shape[1] for x in sigs.values())
        print("-- mixes")
        for c, lv in mixes.items():
            mixed[c] = analysis.mix({k: v[:, :n] for k, v in sigs.items()}, lv)
            r = analysis.report(mixed[c], loop, bpm, a.beats)
            print(fmt_row(c, r) + ("   PEAK OVER 0 dBFS" if r["peak_db"] > 0 else ""))
    if a.png:
        os.makedirs(a.png, exist_ok=True)
        for name, x in sigs.items():
            png.spectrogram_png(os.path.join(a.png, name + ".png"), x, bpm=bpm, beats_per_bar=a.beats, label=name)
        png.stack_png(os.path.join(a.png, "_stems.png"), list(sigs.values()), labels=list(sigs), bpm=bpm,
                      beats_per_bar=a.beats)
        if mixed:
            png.stack_png(os.path.join(a.png, "_mixes.png"), list(mixed.values()), labels=list(mixed), bpm=bpm,
                          beats_per_bar=a.beats)
        print("png: %s" % a.png)
    print("columns: LUFS integrated, short-term max, true peak dBTP, crest dB, loudness range LU, onsets/s, "
          "centroid Hz, sub/low/air energy %, L/R correlation, seam step dB (<~6 ok), seam click dB (<~10 ok)")


if __name__ == "__main__":
    main()
