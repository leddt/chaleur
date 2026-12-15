"""Spectrogram / overview images as PNG (numpy + zlib + struct, no imaging library).

spectrogram_png(path, x): log-frequency (30 Hz - 20 kHz) spectrogram, dB colour
(-90..0 dBFS-ish, inferno-like palette), white bar lines when bpm is given, and a
short-term loudness strip on top (green line, 0 at the top, -40 LUFS at the bottom,
grey rules every 10 dB) with an optional text label. Several stems can be
stacked into one image with stack_png() so a whole song is one picture.
"""
from __future__ import annotations

import struct
import zlib

import numpy as np

from analysis import short_term
from recur import SR

_PALETTE = np.array([  # (pos, r, g, b): inferno-like
    (0.00, 0, 0, 4), (0.15, 31, 12, 72), (0.30, 85, 15, 109), (0.45, 136, 34, 106),
    (0.60, 186, 54, 85), (0.72, 227, 89, 51), (0.84, 249, 140, 10), (0.93, 249, 201, 50),
    (1.00, 252, 255, 164)], dtype=float)

# 3x5 pixel font (rows top to bottom) for labels: lowercase, digits, a few signs.
_GLYPHS = dict(zip(
    "abcdefghijklmnopqrstuvwxyz0123456789_-.+=,: ",
    "010101111101101 110101110101110 011100100100011 110101101101110 111100110100111 "
    "111100110100100 011100101101011 101101111101101 111010010010111 001001001101010 "
    "101101110101101 100100100100111 101111111101101 110101101101101 010101101101010 "
    "110101110100100 010101101110011 110101110101101 011100010001110 111010010010010 "
    "101101101101111 101101101101010 101101111111101 101101010101101 101101010010010 "
    "111001010100111 111101101101111 010110010010111 110001010100111 110001010001110 "
    "101101111001001 111100110001110 011100111101111 111001010010010 111101111101111 "
    "111101111001110 000000000000111 000000111000000 000000000000010 000010111010000 "
    "000111000111000 000000000010100 000010000010000 000000000000000".split()))


def draw_text(rgb: np.ndarray, text: str, x: int = 4, y: int = 4, scale: int = 2,
              color=(255, 255, 255)) -> None:
    """Draws lowercase text into an image in place (unknown chars become spaces)."""
    for ch in text.lower():
        g = _GLYPHS.get(ch, _GLYPHS[" "])
        for i, bit in enumerate(g):
            if bit == "1":
                r, c = y + (i // 3) * scale, x + (i % 3) * scale
                rgb[r:r + scale, c:c + scale] = color
        x += 4 * scale


def colormap(u: np.ndarray) -> np.ndarray:
    u = np.clip(u, 0, 1)
    return np.stack([np.interp(u, _PALETTE[:, 0], _PALETTE[:, c]) for c in (1, 2, 3)], axis=-1).astype(np.uint8)


def write_png(path: str, rgb: np.ndarray) -> None:
    """Writes an (h, w, 3) uint8 array as an RGB PNG."""
    h, w, _ = rgb.shape
    raw = b"".join(b"\x00" + rgb[y].tobytes() for y in range(h))

    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def spectrogram_rgb(x: np.ndarray, width: int = 1400, height: int = 300, bpm: float | None = None,
                    beats_per_bar: int = 4, strip: int = 50, label: str = "") -> np.ndarray:
    m = np.atleast_2d(x).mean(axis=0)
    nfft, hop = 4096, 256
    m = np.pad(m, (nfft // 2, nfft // 2))
    nfr = max(1, (len(m) - nfft) // hop)
    cols = min(width, nfr)
    frames = np.linspace(0, nfr - 1, cols).astype(int)
    win = np.hanning(nfft)
    idx = np.arange(nfft)[None, :] + hop * frames[:, None]
    mag = np.abs(np.fft.rfft(m[idx] * win, axis=1)) / (np.sum(win) / 2)
    f = np.fft.rfftfreq(nfft, 1 / SR)
    edges = np.geomspace(30, 20000, height + 1)
    img = np.empty((height, cols))
    for r in range(height):
        sel = (f >= edges[r]) & (f < edges[r + 1])
        band = mag[:, sel].max(axis=1) if sel.any() else mag[:, np.argmin(np.abs(f - edges[r]))]
        img[height - 1 - r] = 20 * np.log10(band + 1e-9)
    rgb = colormap((img + 90) / 90)
    dur = (len(m) - nfft) / SR
    if bpm:
        bar_s = 60.0 / bpm * beats_per_bar
        for b in np.arange(0, dur, bar_s):
            c = int(b / dur * (cols - 1))
            rgb[:, c] = (rgb[:, c] * 0.4 + 255 * 0.6).astype(np.uint8)
    # loudness strip
    top = np.full((strip, cols, 3), 18, np.uint8)
    st = short_term(x, loop=False, hop=0.05) if np.atleast_2d(x).shape[1] > 3 * SR else np.array([-70.0])
    xs = np.linspace(0, len(st) - 1, cols).astype(int)
    for db_line in (-10, -20, -30):
        top[int((-db_line) / 40 * (strip - 1))] = 50
    ys = np.clip(((-st[xs]) / 40 * (strip - 1)).astype(int), 0, strip - 1)
    top[ys, np.arange(cols)] = (80, 230, 120)
    if label:
        draw_text(top, label)
    return np.concatenate([top, np.full((2, cols, 3), 0, np.uint8), rgb], axis=0)


def spectrogram_png(path: str, x: np.ndarray, **kw) -> None:
    write_png(path, spectrogram_rgb(x, **kw))


def stack_png(path: str, signals: list[np.ndarray], labels: list[str] | None = None, **kw) -> None:
    """One image, signals stacked top to bottom (same width), separated by grey rules."""
    labels = labels or [""] * len(signals)
    imgs = [spectrogram_rgb(s, label=lb, **kw) for s, lb in zip(signals, labels)]
    w = min(i.shape[1] for i in imgs)
    parts = []
    for i in imgs:
        parts += [i[:, :w], np.full((6, w, 3), 120, np.uint8)]
    write_png(path, np.concatenate(parts[:-1], axis=0))
