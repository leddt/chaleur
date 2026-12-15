"""Per-stem mastering, one-shot (stinger) mastering, and Ogg Vorbis I/O via ffmpeg.

Stems are normalized to STEM_TARGET_LUFS (gated integrated, loop-aware) under a
true-peak-aware brick-wall ceiling, so a mix level of 1.0 means the same loudness
for every stem and the song's trim_db values can stay 0 (same convention as
tools/sfx/measure_stems.py, whose TARGET is also -18).
"""
from __future__ import annotations

import subprocess

import numpy as np

import fx
from analysis import integrated, momentary, peak_db
from engine import loop_process
from recur import SR

STEM_TARGET_LUFS = -18.0
STINGER_TARGET_LUFS = -11.0      # loudest 400 ms window of a one-shot: it must stand out over
                                 # final_lap (-14 LUFS), which Music also ducks by 6 dB under it
CEILING_DB = -1.0


def master_stem(x: np.ndarray, target: float = STEM_TARGET_LUFS, ceiling: float = CEILING_DB,
                hp_hz: float = 25.0) -> tuple[np.ndarray, dict]:
    """Loop-safe: rumble/DC high-pass (hp_hz; render.py uses 32 Hz on kick-heavy stems:
    energy below ~35 Hz only eats headroom), gain to target loudness, limiter, iterated
    so the limited result lands on target. Returns (audio, info{gain_db, limit_db})."""
    x = loop_process(x, lambda y: fx.hp(y, hp_hz, 0.6))
    if integrated(x) <= -69.0:
        return x, {"gain_db": 0.0, "limit_db": 0.0, "lufs": -70.0}
    gain = target - integrated(x)
    y = x
    for _ in range(3):
        y = loop_process(x * fx.db(gain), lambda z: fx.limit(z, ceiling))
        err = target - integrated(y)
        gain += err
        if abs(err) < 0.05:
            break
    over = peak_db(x) + gain - ceiling
    if peak_db(y) > ceiling:                       # safety (true-peak detector is approximate)
        y *= fx.db(ceiling - peak_db(y))
    return y, {"gain_db": float(gain), "limit_db": float(max(0.0, over)), "lufs": integrated(y)}


def master_oneshot(x: np.ndarray, target: float = STINGER_TARGET_LUFS, ceiling: float = CEILING_DB,
                   floor_db: float = -70.0) -> np.ndarray:
    """Stingers: high-pass, trim silent tail, edge fades, loudest-400 ms to target, limit."""
    x = fx.hp(np.atleast_2d(x), 25.0, 0.6)
    env = np.max(np.abs(x), axis=0)
    loud = np.nonzero(env > env.max() * 10 ** (floor_db / 20))[0]
    end = min(x.shape[1], (loud[-1] if len(loud) else 0) + int(0.05 * SR))
    x = x[:, :end].copy()
    fi, fo = int(0.001 * SR), min(int(0.03 * SR), x.shape[1] // 4)
    x[:, :fi] *= np.linspace(0, 1, fi)
    x[:, -fo:] *= np.linspace(1, 0, fo)
    gain = target - float(momentary(x, loop=False).max())
    pad = np.zeros((2, int(0.05 * SR)))
    y = fx.limit(np.concatenate([x * fx.db(gain), pad], axis=1), ceiling)[:, :x.shape[1]]
    if peak_db(y) > ceiling:
        y *= fx.db(ceiling - peak_db(y))
    return y


def encode_ogg(x: np.ndarray, path: str, quality: int = 7) -> None:
    """Stereo float -> Ogg Vorbis (bit-exact flags: same input, same file)."""
    data = np.ascontiguousarray(np.clip(x, -1, 1).T.astype("<f4")).tobytes()
    cmd = ["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "pipe:0",
           "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
           "-c:a", "libvorbis", "-q:a", str(quality), path]
    subprocess.run(cmd, input=data, check=True)


def decode(path: str) -> np.ndarray:
    """Any audio file -> (2, n) float64 at SR (ffmpeg)."""
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype="<f4").reshape(-1, 2).T.astype(np.float64)


def write_wav(x: np.ndarray, path: str) -> None:
    """32-bit float stereo WAV (scratch listening copies for humans, not for the game)."""
    from scipy.io import wavfile
    wavfile.write(path, SR, np.ascontiguousarray(np.atleast_2d(x).T.astype(np.float32)))
