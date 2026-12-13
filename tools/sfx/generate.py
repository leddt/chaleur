#!/usr/bin/env python3
"""Renders every synthesized cue to game/assets/sfx/<cue>.wav (mono, 44.1 kHz, 16-bit)
and the music stingers to game/assets/music/stingers/<id>.wav, then rewrites the
analysis table in tools/sfx/README.md (it also covers the imported legacy cues).

Deterministic: each cue gets its own RNG seeded from its name.
    python3 tools/sfx/generate.py [--only cue ...] [--report-only]
"""
from __future__ import annotations

import argparse
import os
import re
import zlib

import numpy as np

import cues_ambience
import cues_race
import cues_ui
from analysis import read_wav, report_row, write_wav
from mastering import master

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SFX_DIR = os.path.join(ROOT, "game", "assets", "sfx")
STINGER_DIR = os.path.join(ROOT, "game", "assets", "music", "stingers")
README = os.path.join(os.path.dirname(os.path.abspath(__file__)), "README.md")

SFX = {**cues_ui.CUES, **cues_race.CUES, **cues_ambience.CUES}
STINGERS = cues_ambience.STINGERS
LOOPS = cues_ambience.LOOPS


def render(name: str, recipe, out_dir: str) -> None:
    rng = np.random.default_rng(zlib.crc32(name.encode()))
    x = master(name, recipe(rng), loop=name in LOOPS)
    write_wav(os.path.join(out_dir, name + ".wav"), x)
    print("rendered", name)


def table() -> str:
    lines = [
        "| Cue | Source | Dur (s) | Peak dBFS | RMS dB | Max 100 ms LUFS | DC | Clipped | Loop seam |",
        "|---|---|---|---|---|---|---|---|---|",
    ]
    entries = [(d, f) for d in (SFX_DIR, STINGER_DIR) for f in sorted(os.listdir(d)) if f.endswith(".wav")]
    for directory, file in entries:
        name = file[:-4]
        r = report_row(name, read_wav(os.path.join(directory, file)), name in LOOPS)
        source = "synth" if name in SFX or name in STINGERS else "v1 recording"
        if directory == STINGER_DIR:
            source += " (stinger)"
        lines.append("| `%s` | %s | %.2f | %.1f | %.1f | %.1f | %.4f | %d | %s |" % (
            name, source, r["dur"], r["peak"], r["rms"], r["mlufs"], r["dc"], r["clipped"], r["seam"] or "-"))
    return "\n".join(lines)


def update_readme() -> None:
    with open(README, encoding="utf-8") as f:
        text = f.read()
    text = re.sub(r"(<!-- table:start -->\n).*?(<!-- table:end -->)",
                  lambda m: m.group(1) + table() + "\n" + m.group(2), text, flags=re.S)
    with open(README, "w", encoding="utf-8") as f:
        f.write(text)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--only", nargs="*", default=None, help="render only these cue names")
    parser.add_argument("--report-only", action="store_true", help="skip rendering, refresh README table")
    args = parser.parse_args()
    if not args.report_only:
        os.makedirs(SFX_DIR, exist_ok=True)
        os.makedirs(STINGER_DIR, exist_ok=True)
        for name, recipe in SFX.items():
            if args.only is None or name in args.only:
                render(name, recipe, SFX_DIR)
        for name, recipe in STINGERS.items():
            if args.only is None or name in args.only:
                render(name, recipe, STINGER_DIR)
    update_readme()


if __name__ == "__main__":
    main()
