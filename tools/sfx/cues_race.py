"""Race-event cues: mechanics, heat economy, track events."""
from __future__ import annotations

import numpy as np

import dsp
import voices as v


def _metal_click(rng: np.random.Generator, base: float, seconds: float = 0.05) -> np.ndarray:
    """Inharmonic metallic click (gearbox detent)."""
    partials = [(1.0, 1.0), (1.61, 0.7), (2.39, 0.5), (3.3, 0.3)]
    tone = dsp.additive(base, seconds, partials) * dsp.env_exp(seconds, seconds / 6)
    return dsp.mix_at(tone, v.tick(rng, base * 1.8, 0.008, 1.0), 0.0, 0.6)


def _clunk(rng: np.random.Generator, pitch: float = 1.0) -> np.ndarray:
    out = v.thump(150 * pitch, 85 * pitch, 0.16, 0.04) * 0.45
    out = dsp.mix_at(out, _metal_click(rng, 1800 * pitch), 0.0, 0.8)
    return dsp.mix_at(out, _metal_click(rng, 2500 * pitch, 0.035), 0.055, 0.5)  # lever seats


def gear_shift(rng: np.random.Generator) -> np.ndarray:
    return dsp.reverb(_clunk(rng), rng, 0.3, 0.07)


def gear_double(rng: np.random.Generator) -> np.ndarray:
    out = _clunk(rng, 0.95) * 0.75
    out = dsp.mix_at(out, _clunk(rng, 1.08), 0.11)
    return dsp.reverb(out, rng, 0.35, 0.08)


def heat_pay(rng: np.random.Generator) -> np.ndarray:
    seconds = 0.75
    hiss = dsp.svf(dsp.white(rng, seconds), dsp.exp_ramp(7000, 2600, seconds), 0.8, "bp")
    hiss *= dsp.env_adsr(seconds, 0.01, 0.15, 0.45, 0.45)
    pops = dsp.svf(dsp.crackle(rng, seconds, 260), 3500, 1.5, "hp")
    pops *= dsp.env_ad(seconds, 0.005, 3.0) * 1.6
    body = dsp.svf(dsp.pink(rng, seconds), 900, 0.7, "bp") * dsp.env_exp(seconds, 0.08) * 0.5
    return hiss + pops + body


def cooldown(rng: np.random.Generator) -> np.ndarray:
    seconds = 1.0
    steam = dsp.svf(dsp.white(rng, seconds), dsp.exp_ramp(5200, 850, seconds), 1.8, "bp")
    steam *= dsp.env_adsr(seconds, 0.03, 0.2, 0.6, 0.65)
    whistle = dsp.sine(dsp.exp_ramp(2400, 1500, seconds), seconds) * dsp.env_ad(seconds, 0.05, 4.0) * 0.06
    out = steam + whistle
    return dsp.reverb(out, rng, 0.6, 0.12)


def stress(rng: np.random.Generator) -> np.ndarray:
    def blip_pair(at: float, out: np.ndarray) -> np.ndarray:
        for note in (81, 82):  # A5 + Bb5: minor second, deliberately tense
            tone = dsp.square(dsp.midi_hz(note), 0.1, 10) * dsp.env_adsr(0.1, 0.002, 0.02, 0.7, 0.04)
            out = dsp.mix_at(out, dsp.svf(tone, 2600, 0.7, "lp"), at, 0.5)
        return out
    out = v.paper(rng, 0.05, 2500, 6000, 0.5) * 0.6  # the stress card snaps over
    out = blip_pair(0.04, out)
    out = blip_pair(0.2, out)
    return dsp.reverb(out, rng, 0.4, 0.1)


def boost(rng: np.random.Generator) -> np.ndarray:
    seconds = 1.15
    spool_f = dsp.exp_ramp(320, 2100, seconds)
    spool = dsp.additive(spool_f, seconds, [(1, 1.0), (2, 0.25)]) * dsp.ramp(0.05, 0.5, seconds, 1.8)
    spool *= dsp.env_adsr(seconds, 0.05, 0.1, 1.0, 0.2)
    air = v.whoosh(rng, seconds, 400, 5200, 2200, peak_at=0.75, q=1.2) * 0.9
    out = spool + air
    blowoff = dsp.svf(dsp.white(rng, 0.25), dsp.exp_ramp(6000, 2500, 0.25), 1.0, "bp")
    out = dsp.mix_at(out, blowoff * dsp.env_ad(0.25, 0.005, 3.0), 0.9, 0.6)  # "pssh"
    return dsp.reverb(out, rng, 0.5, 0.1)


def adrenaline(rng: np.random.Generator) -> np.ndarray:
    out = dsp.silence(1.1)
    for at, gain in ((0.0, 1.0), (0.17, 0.75)):  # lub-dub
        out = dsp.mix_at(out, v.thump(95, 48, 0.2, 0.06), at, gain)
    seconds = 0.8
    rise_f = dsp.exp_ramp(dsp.midi_hz(57), dsp.midi_hz(69), seconds)  # A3 -> A4
    rise = dsp.saw(rise_f, seconds, 24) + 0.6 * dsp.saw(rise_f * 1.5, seconds, 16)  # + fifth
    rise = dsp.svf(rise, dsp.exp_ramp(500, 4200, seconds), 1.2, "lp")
    rise *= dsp.ramp(0.0, 1.0, seconds, 2.0) * dsp.env_adsr(seconds, 0.01, 0.01, 1.0, 0.12)
    out = dsp.mix_at(out, rise, 0.3, 0.35)
    return dsp.reverb(out, rng, 0.6, 0.12)


def slipstream(rng: np.random.Generator) -> np.ndarray:
    seconds = 1.1
    out = v.whoosh(rng, seconds, 250, 2600, 500, peak_at=0.55, q=1.1)
    hollow = dsp.sine(dsp.exp_ramp(900, 520, seconds), seconds) * dsp.env_ad(seconds, 0.4, 3.0) * 0.05
    out = out + hollow
    return dsp.reverb(out, rng, 0.7, 0.15)


def corner_ok(rng: np.random.Generator) -> np.ndarray:
    out = v.chime(dsp.midi_hz(81), 0.5) * 0.8                 # A5
    out = dsp.mix_at(out, v.chime(dsp.midi_hz(88), 0.7), 0.09)  # E6
    return dsp.reverb(out, rng, 0.9, 0.18)


def corner_over(rng: np.random.Generator) -> np.ndarray:
    out = dsp.silence(0.42)
    for at in (0.0, 0.17):
        tone = dsp.square(880, 0.12, 12) * dsp.env_adsr(0.12, 0.003, 0.02, 0.8, 0.03)
        tone += dsp.square(932, 0.12, 12) * 0.25 * dsp.env_adsr(0.12, 0.003, 0.02, 0.8, 0.03)
        out = dsp.mix_at(out, dsp.svf(tone, 2400, 0.7, "lp"), at)
    return dsp.reverb(out, rng, 0.35, 0.1)


def blocked(rng: np.random.Generator) -> np.ndarray:
    out = v.thump(120, 52, 0.3, 0.07)
    crunch = dsp.svf(dsp.white(rng, 0.09), 900, 0.8, "lp") * dsp.env_exp(0.09, 0.02)
    out = dsp.mix_at(out, crunch, 0.0, 1.0)
    squeal = v.screech(rng, 0.22, 2300) * dsp.env_adsr(0.22, 0.02, 0.05, 0.6, 0.12)
    out = dsp.mix_at(out, squeal, 0.0, 0.12)
    return dsp.reverb(out, rng, 0.35, 0.08)


def lap(rng: np.random.Generator) -> np.ndarray:
    out = v.bell(dsp.midi_hz(81), 1.6) * 0.8                 # A5
    out = dsp.mix_at(out, v.bell(dsp.midi_hz(88), 1.4, 0.8), 0.14, 0.6)
    return dsp.reverb(out, rng, 1.2, 0.2)


def finish(rng: np.random.Generator) -> np.ndarray:
    # C major arpeggio (relative major of the A-minor soundtrack) then a held chord.
    out = dsp.silence(2.2)
    for i, note in enumerate((60, 64, 67)):
        out = dsp.mix_at(out, v.brass(dsp.midi_hz(note), 0.16, rng), i * 0.12, 0.7)
    for note in (60, 64, 67, 72):
        out = dsp.mix_at(out, v.brass(dsp.midi_hz(note), 1.25, rng), 0.38, 0.45)
    out = dsp.mix_at(out, v.bell(dsp.midi_hz(84), 1.2, 0.6), 0.38, 0.25)
    out = dsp.mix_at(out, v.thump(110, 55, 0.3, 0.08), 0.38, 0.6)
    return dsp.reverb(out, rng, 1.3, 0.22)


def turn_start(rng: np.random.Generator) -> np.ndarray:
    out = v.brass(dsp.midi_hz(57), 0.12, rng) * 0.6                    # A3
    out = dsp.mix_at(out, v.brass(dsp.midi_hz(64), 0.45, rng), 0.1, 0.6)  # E4
    out = dsp.mix_at(out, v.brass(dsp.midi_hz(69), 0.45, rng), 0.1, 0.4)  # A4
    out = dsp.mix_at(out, v.thump(140, 60, 0.25, 0.06), 0.1, 0.7)
    hat = dsp.svf(dsp.white(rng, 0.15), 7000, 0.8, "hp") * dsp.env_exp(0.15, 0.03)
    out = dsp.mix_at(out, hat, 0.1, 0.1)
    return dsp.reverb(out, rng, 0.8, 0.15)


def handoff(rng: np.random.Generator) -> np.ndarray:
    out = dsp.silence(1.0)
    for i, note in enumerate((72, 76, 79)):  # C5 E5 G5
        out = dsp.mix_at(out, v.chime(dsp.midi_hz(note), 0.7), i * 0.13, 0.6)
    return dsp.reverb(out, rng, 1.0, 0.2)


def plan_locked(rng: np.random.Generator) -> np.ndarray:
    out = _metal_click(rng, 2100, 0.04) * 0.5
    out = dsp.mix_at(out, v.thump(150, 90, 0.1, 0.025), 0.0, 0.5)
    out = dsp.mix_at(out, v.chime(dsp.midi_hz(67), 0.35), 0.05, 0.45)  # G4
    out = dsp.mix_at(out, v.chime(dsp.midi_hz(74), 0.35), 0.05, 0.3)   # D5
    return dsp.reverb(out, rng, 0.5, 0.12)


def round_start(rng: np.random.Generator) -> np.ndarray:
    # Start lights: three red beeps, then the green "go".
    out = dsp.silence(2.0)
    def beep(freq: float, seconds: float) -> np.ndarray:
        tone = dsp.additive(freq, seconds, [(1, 1.0), (3, 0.18), (5, 0.06)])
        return tone * dsp.env_adsr(seconds, 0.004, 0.03, 0.75, 0.04)
    for i in range(3):
        out = dsp.mix_at(out, beep(dsp.midi_hz(69), 0.16), i * 0.42, 0.6)  # A4
    out = dsp.mix_at(out, beep(dsp.midi_hz(81), 0.5), 1.26, 0.75)          # A5
    return dsp.reverb(out, rng, 0.6, 0.12)


CUES = {
    "gear_shift": gear_shift,
    "gear_double": gear_double,
    "heat_pay": heat_pay,
    "cooldown": cooldown,
    "stress": stress,
    "boost": boost,
    "adrenaline": adrenaline,
    "slipstream": slipstream,
    "corner_ok": corner_ok,
    "corner_over": corner_over,
    "blocked": blocked,
    "lap": lap,
    "finish": finish,
    "turn_start": turn_start,
    "handoff": handoff,
    "plan_locked": plan_locked,
    "round_start": round_start,
}
