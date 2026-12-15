#!/usr/bin/env python3
"""Repairs a third-party loop Ogg in place: DC / rumble and a click at the loop seam.

    python3 tools/music/fix_loop.py game/assets/music/coop/synth.ogg [--hp 20] [--ms 5]

Loop-safe high-pass (engine.loop_process: no seam transient from the filter state),
then the jump between the last and the first sample is spread over `ms` on each side
of the seam with a raised-cosine correction (half on the tail, half on the head), so the
waveform is continuous across the wrap. Length, tempo, pitch and content are unchanged.
Peaks above -1 dBFS (a removed DC offset re-centres the waveform) are scaled down,
so re-measure the stem's trim_db. Re-encodes Ogg Vorbis q7. Used once on coop/synth.ogg (DC -0.2, 0.73 full-scale jump).
"""
from __future__ import annotations

import os
import sys

import _bootstrap  # noqa: F401  (venv re-exec + sys.path)

import argparse  # noqa: E402

import numpy as np  # noqa: E402

import fx  # noqa: E402
from engine import loop_process  # noqa: E402
from master import decode, encode_ogg  # noqa: E402
from recur import SR  # noqa: E402


def repair(x: np.ndarray, hp_hz: float = 20.0, ms: float = 5.0) -> np.ndarray:
    y = loop_process(x, lambda z: fx.hp(z, hp_hz, 0.707))
    w = int(ms * SR / 1000)
    jump = y[:, :1] - y[:, -1:]                      # what the wrap would step by
    ramp = 0.5 * (1 - np.cos(np.linspace(0, np.pi, w)))   # 0 -> 1
    y[:, -w:] += 0.5 * jump * ramp                   # tail rises half way to the head...
    y[:, :w] -= 0.5 * jump * (1 - ramp)              # ...head starts half way from the tail
    peak = np.max(np.abs(y))
    if peak > 10 ** (-1 / 20):                       # DC gone, the waveform re-centres: keep
        y *= 10 ** (-1 / 20) / peak                  # -1 dBFS (re-measure the stem's trim_db)
    return y


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("path")
    ap.add_argument("--hp", type=float, default=20.0)
    ap.add_argument("--ms", type=float, default=5.0)
    a = ap.parse_args()
    x = decode(a.path)
    y = repair(x, a.hp, a.ms)
    print("%s: %d samples, DC %s -> %s, seam jump %.3f -> %.4f" % (
        os.path.basename(a.path), x.shape[1], np.round(x.mean(axis=1), 3), np.round(y.mean(axis=1), 5),
        np.max(np.abs(x[:, 0] - x[:, -1])), np.max(np.abs(y[:, 0] - y[:, -1]))))
    encode_ogg(y, a.path)


if __name__ == "__main__":
    sys.exit(main())
