"""Ambience loop and music stingers (longer renders; static FFT filtering for speed)."""
from __future__ import annotations

import numpy as np

import dsp
import voices as v

CROWD_LOOP_SECONDS = 24.0
_CROSSFADE_SECONDS = 3.0


def _slow_lfo(rng: np.random.Generator, seconds: float, hz: float) -> np.ndarray:
    """Smooth random modulation in [0, 1]."""
    x = dsp.fft_filter(dsp.white(rng, seconds), lambda f: 1.0 / (1.0 + (f / hz) ** 4))
    x = (x - x.min()) / (x.max() - x.min() + 1e-12)
    return x


def _murmur_group(rng: np.random.Generator, seconds: float) -> np.ndarray:
    """One cluster of distant voices: vowel-ish formants with syllabic flutter."""
    f1, f2 = rng.uniform(350, 750), rng.uniform(1100, 2200)
    src = dsp.pink(rng, seconds)
    voice = dsp.fft_filter(src, dsp.band(f1 * 0.8, f1 * 1.25, 2)) \
        + 0.6 * dsp.fft_filter(src, dsp.band(f2 * 0.85, f2 * 1.15, 2))
    syllables = 0.55 + 0.45 * _slow_lfo(rng, seconds, rng.uniform(3.0, 6.0))
    swell = 0.3 + 0.7 * _slow_lfo(rng, seconds, rng.uniform(0.15, 0.4))
    return voice * syllables * swell


def _far_engine_pass(rng: np.random.Generator, seconds: float) -> np.ndarray:
    """A car passing far away: Doppler pitch drop, heavy distance low-pass."""
    t = np.linspace(-1, 1, dsp.n_samples(seconds))
    base = rng.uniform(95, 130)
    freq = base * (1.0 - 0.12 * np.tanh(t * 3.0))
    tone = dsp.saw(freq, seconds, 18) + 0.5 * dsp.saw(freq * 0.5, seconds, 18)
    tone = dsp.fft_filter(tone, dsp.band(70, 900, 1.5))
    return tone * np.exp(-(t * 2.2) ** 2)


def crowd_loop(rng: np.random.Generator) -> np.ndarray:
    seconds = CROWD_LOOP_SECONDS + _CROSSFADE_SECONDS
    bed = sum(_murmur_group(rng, seconds) for _ in range(8))
    bed = bed / np.sqrt(np.mean(bed ** 2))
    air = dsp.fft_filter(dsp.pink(rng, seconds), dsp.band(120, 5000, 1)) * 0.25
    out = bed + air
    for _ in range(3):  # occasional cheers rising out of the bed
        length = rng.uniform(1.6, 3.0)
        cheer = dsp.fft_filter(dsp.pink(rng, length), dsp.band(700, 3600, 2))
        cheer *= np.sin(np.linspace(0, np.pi, len(cheer))) ** 2
        out = dsp.mix_at(out, cheer, rng.uniform(1.0, seconds - length - 1.0), 0.9)
    for at in (rng.uniform(2, 7), rng.uniform(13, 19)):
        out = dsp.mix_at(out, _far_engine_pass(rng, 4.0), at, 0.5)
    out = out[:dsp.n_samples(seconds)]
    out = dsp.dc_block(out)
    return dsp.loop_crossfade(out, CROWD_LOOP_SECONDS)


def stinger_final_lap(rng: np.random.Generator) -> np.ndarray:
    """One bar at 120 BPM (2 s), A minor: rising brass arpeggio landing on a hit."""
    out = dsp.silence(2.6)
    sixteenth = 0.125
    for i, note in enumerate((57, 60, 64, 69, 72, 76)):  # A3 C4 E4 A4 C5 E5
        out = dsp.mix_at(out, v.brass(dsp.midi_hz(note), sixteenth * 1.6, rng), i * sixteenth * 2, 0.55)
    for note in (57, 64, 69, 72):
        out = dsp.mix_at(out, v.brass(dsp.midi_hz(note), 1.0, rng), 1.5, 0.4)
    out = dsp.mix_at(out, v.thump(120, 50, 0.4, 0.1), 1.5, 0.8)
    crash = dsp.fft_filter(dsp.white(rng, 1.0), dsp.band(4000, 14000, 1)) * dsp.env_exp(1.0, 0.25)
    out = dsp.mix_at(out, crash, 1.5, 0.2)
    return dsp.reverb(out, rng, 1.2, 0.2)


def stinger_victory(rng: np.random.Generator) -> np.ndarray:
    """A -> C major lift (bVI-bVII-I feel: F G C), one bar, for the podium."""
    out = dsp.silence(3.2)
    for at, chord in ((0.0, (53, 57, 60)), (0.5, (55, 59, 62)), (1.0, (48, 60, 64, 67, 72))):
        length = 0.45 if at < 1.0 else 1.6
        for note in chord:
            out = dsp.mix_at(out, v.brass(dsp.midi_hz(note), length, rng), at, 0.32)
        out = dsp.mix_at(out, v.thump(110, 55, 0.3, 0.08), at, 0.6)
    out = dsp.mix_at(out, v.bell(dsp.midi_hz(84), 1.8, 0.7), 1.0, 0.3)
    return dsp.reverb(out, rng, 1.4, 0.22)


CUES = {"crowd_loop": crowd_loop}
STINGERS = {"final_lap": stinger_final_lap, "victory": stinger_victory}
LOOPS = {"crowd_loop"}
