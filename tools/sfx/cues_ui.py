"""UI and card cues (short, dry, quiet)."""
from __future__ import annotations

import numpy as np

import dsp
import voices as v


def ui_click(rng: np.random.Generator) -> np.ndarray:
    out = v.tick(rng, 3200, 0.010, 1.5) * 0.8
    out = dsp.mix_at(out, v.blip(2350, 0.06, 0.012, 0.15), 0.0005, 0.55)
    return dsp.mix_at(out, v.thump(260, 150, 0.05, 0.012), 0.0, 0.35)


def ui_hover(rng: np.random.Generator) -> np.ndarray:
    out = v.blip(3100, 0.05, 0.010, 0.05) * 0.6
    return dsp.mix_at(out, v.tick(rng, 5200, 0.006, 2.0), 0.0, 0.3)


def ui_confirm(rng: np.random.Generator) -> np.ndarray:
    out = v.chime(dsp.midi_hz(84), 0.22) * 0.8                 # C6
    out = dsp.mix_at(out, v.chime(dsp.midi_hz(91), 0.35), 0.07)  # G6
    out = dsp.mix_at(out, v.tick(rng, 2800, 0.008), 0.0, 0.5)
    return dsp.reverb(out, rng, 0.5, 0.12)


def ui_back(rng: np.random.Generator) -> np.ndarray:
    out = v.chime(dsp.midi_hz(79), 0.16) * 0.8                 # G5
    out = dsp.mix_at(out, v.chime(dsp.midi_hz(72), 0.25), 0.06)  # C5
    out = dsp.mix_at(out, v.tick(rng, 2000, 0.008), 0.0, 0.4)
    return dsp.reverb(out, rng, 0.4, 0.08)


def ui_error(rng: np.random.Generator) -> np.ndarray:
    def bonk(freq: float) -> np.ndarray:
        tone = dsp.square(freq, 0.12, 12) * dsp.env_adsr(0.12, 0.003, 0.03, 0.6, 0.05)
        return dsp.svf(tone, 1100, 0.8, "lp")
    out = bonk(155.0)
    out = dsp.mix_at(out, bonk(146.0), 0.13)  # a semitone-ish lower: "nope"
    return dsp.mix_at(out, v.thump(140, 80, 0.12, 0.04), 0.0, 0.5)


def card_select(rng: np.random.Generator) -> np.ndarray:
    out = v.paper(rng, 0.07, 1800, 5200, attack=0.6) * 0.9
    return dsp.mix_at(out, v.tick(rng, 4200, 0.008), 0.055, 0.35)


def card_deselect(rng: np.random.Generator) -> np.ndarray:
    out = v.paper(rng, 0.08, 4200, 1600, attack=0.25) * 0.9
    return dsp.mix_at(out, v.thump(180, 110, 0.06, 0.015), 0.05, 0.25)


def card_play(rng: np.random.Generator) -> np.ndarray:
    out = v.paper(rng, 0.13, 1500, 4800, attack=0.7)
    out = dsp.mix_at(out, v.thump(170, 95, 0.12, 0.03), 0.105, 0.8)
    out = dsp.mix_at(out, v.tick(rng, 2600, 0.010, 1.2), 0.105, 0.5)
    return dsp.reverb(out, rng, 0.35, 0.08)


def card_flip(rng: np.random.Generator) -> np.ndarray:
    out = v.paper(rng, 0.045, 2500, 6000, attack=0.5) * 0.8
    out = dsp.mix_at(out, v.paper(rng, 0.05, 3000, 7000, attack=0.4), 0.05)
    return dsp.mix_at(out, v.tick(rng, 3600, 0.010, 1.5), 0.095, 0.6)  # the face lands


def card_draw(rng: np.random.Generator) -> np.ndarray:
    out = v.paper(rng, 0.16, 1200, 4400, attack=0.55)
    return dsp.mix_at(out, v.tick(rng, 3000, 0.008), 0.15, 0.3)


def card_shuffle(rng: np.random.Generator) -> np.ndarray:
    out = dsp.silence(0.85)
    # Riffle: a dense run of micro-slides and ticks that accelerates then settles.
    times = np.cumsum(rng.uniform(0.022, 0.05, 22))
    times = times / times[-1] * 0.62
    for i, at in enumerate(times):
        gain = 0.45 + 0.4 * np.sin(np.pi * i / len(times))
        out = dsp.mix_at(out, v.paper(rng, 0.04, rng.uniform(2200, 3500), rng.uniform(4500, 7500), 0.3),
                         at, gain)
        out = dsp.mix_at(out, v.tick(rng, rng.uniform(2500, 5000), 0.006), at + 0.03, 0.25 * gain)
    out = dsp.mix_at(out, v.thump(150, 90, 0.1, 0.025), 0.68, 0.5)  # squared up on the table
    return dsp.reverb(out, rng, 0.3, 0.06)


def card_discard(rng: np.random.Generator) -> np.ndarray:
    out = v.paper(rng, 0.17, 3800, 1300, attack=0.3)
    out = dsp.mix_at(out, v.thump(130, 75, 0.14, 0.035), 0.13, 0.7)
    return dsp.reverb(out, rng, 0.35, 0.08)


CUES = {
    "ui_click": ui_click,
    "ui_hover": ui_hover,
    "ui_confirm": ui_confirm,
    "ui_back": ui_back,
    "ui_error": ui_error,
    "card_select": card_select,
    "card_deselect": card_deselect,
    "card_play": card_play,
    "card_flip": card_flip,
    "card_draw": card_draw,
    "card_shuffle": card_shuffle,
    "card_discard": card_discard,
}
