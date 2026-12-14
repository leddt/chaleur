"""Basses, pads and keys: voice factories for Ctx.play.

Each factory takes sound options and returns `voice(nc) -> audio`. Per-note params
in note.p override the factory options of the same name (e.g. p={'cutoff': 900}).
Automation: options listed as "auto" read Ctx.play(auto={name: Curve}) per sample.
"""
from __future__ import annotations

import numpy as np

import osc
from recur import SR, feedback_comb, onepole, svf


def _opt(nc, opts: dict) -> dict:
    return {**opts, **{k: v for k, v in nc.p.items() if k in opts}}


def _freq(nc, dur: float, glide: float) -> np.ndarray | float:
    if nc.glide_from and glide > 0:
        return osc.glide(nc.glide_from, nc.hz, dur, glide)
    return nc.hz


def karplus(hz: float, dur: float, rng, decay: float = 1.2, bright: float = 0.5,
            pick: float = 0.2) -> np.ndarray:
    """Karplus-Strong string, exactly tuned: rendered at the nearest integer period
    above hz, then resampled to hz. bright 0..1 (excitation/loop damping), pick =
    pluck position 0..0.5 (comb-filters the excitation)."""
    period = int(np.floor(SR / hz))
    f_int = SR / period
    m = osc.n_of(dur * hz / f_int) + 2
    exc = rng.uniform(-1, 1, period)
    exc = onepole(exc, 1500 + 9000 * bright)
    pk = max(1, int(pick * period))
    exc = exc - 0.9 * np.concatenate([np.zeros(pk), exc[:-pk]])
    g = 10 ** (-3 * period / (decay * SR))
    y = feedback_comb(np.pad(exc, (0, m - period)), period, g, damp=1.0 - 0.6 * bright)
    t_out = np.arange(osc.n_of(dur)) * (f_int / hz)
    return np.interp(t_out, np.arange(len(y)), y)


# ---------------------------------------------------------------- basses

def sub_bass(harm: float = 0.12, a: float = 0.006, r: float = 0.07, glide: float = 0.05,
             drive: float = 1.2, gain: float = 0.9):
    """Sine sub with a touch of 2nd/3rd harmonic so it reads on small speakers."""
    opts = dict(harm=harm, a=a, r=r, glide=glide, drive=drive, gain=gain)

    def voice(nc):
        o = _opt(nc, opts)
        env = osc.adsr(nc.gate, 0.0 if nc.legato else o["a"], 0.05, 1.0, o["r"])
        dur = len(env) / SR
        f = _freq(nc, dur, o["glide"])
        x = osc.sine(f, dur) + o["harm"] * osc.sine(np.asarray(f) * 2, dur) + o["harm"] * 0.4 * osc.sine(np.asarray(f) * 3, dur)
        return np.tanh(o["drive"] * x * env) / np.tanh(o["drive"]) * o["gain"] * (0.6 + 0.4 * nc.vel)
    return voice


def analog_bass(wave: str = "saw", cutoff: float = 220.0, env_amt: float = 1600.0,
                decay: float = 0.18, res: float = 1.1, a: float = 0.003, d: float = 0.25,
                s: float = 0.7, r: float = 0.06, sub: float = 0.5, drive: float = 1.8,
                glide: float = 0.06, keytrack: float = 0.5, gain: float = 0.8):
    """Mono synth bass: saw/square/pulse (+ sub octave sine) into a resonant TPT
    low-pass with its own decay envelope (auto: 'cutoff'). Accents (vel) open it more."""
    opts = dict(wave=wave, cutoff=cutoff, env_amt=env_amt, decay=decay, res=res, a=a, d=d, s=s,
                r=r, sub=sub, drive=drive, glide=glide, keytrack=keytrack, gain=gain)

    def voice(nc):
        o = _opt(nc, opts)
        env = osc.adsr(nc.gate, 0.0005 if nc.legato else o["a"], o["d"], o["s"], o["r"])
        dur = len(env) / SR
        m = len(env)
        f = _freq(nc, dur, o["glide"])
        x = {"saw": osc.saw, "square": osc.square}.get(o["wave"], lambda ff, dd: osc.pulse(ff, dd, 0.3))(f, dur)
        x = x + o["sub"] * osc.sine(np.asarray(f) / 2, dur)
        t = np.arange(m) / SR
        base = nc.curve("cutoff", m, o["cutoff"]) * (nc.hz / 110.0) ** o["keytrack"]
        fenv = 0.0 if nc.legato else np.exp(-t / o["decay"])
        cut = base + o["env_amt"] * (0.4 + 0.6 * nc.vel) * fenv
        y = svf(x, np.clip(cut, 30, 16000), o["res"], "lp")
        return np.tanh(o["drive"] * y * env) / np.tanh(o["drive"]) * o["gain"] * (0.65 + 0.35 * nc.vel)
    return voice


def pluck_bass(decay: float = 1.4, bright: float = 0.35, body: float = 0.6, r: float = 0.05,
               gain: float = 1.0):
    """Fingered/plucked bass: Karplus-Strong string + sine body, muted at key-up."""
    opts = dict(decay=decay, bright=bright, body=body, r=r, gain=gain)

    def voice(nc):
        o = _opt(nc, opts)
        dur = nc.gate + o["r"]
        x = karplus(nc.hz, dur, nc.rng, o["decay"], o["bright"] * (0.6 + 0.4 * nc.vel), 0.18)
        x = x / (np.max(np.abs(x)) + 1e-9)
        x += o["body"] * osc.sine(nc.hz, dur) * osc.perc(dur, o["decay"] * 0.5, 0.004)
        env = np.ones(len(x))
        nr = osc.n_of(o["r"])
        env[-nr:] = np.linspace(1, 0, nr) ** 2
        return svf(x * env, 2500, 0.7, "lp") * o["gain"] * 0.6 * (0.5 + 0.5 * nc.vel)
    return voice


# ---------------------------------------------------------------- pads

def supersaw_pad(voices: int = 7, detune: float = 16.0, cutoff: float = 2200.0, res: float = 0.8,
                 a: float = 0.5, d: float = 1.0, s: float = 0.85, r: float = 1.4, gain: float = 0.35):
    """Stereo detuned saw stack with a slow-moving low-pass (auto: 'cutoff')."""
    opts = dict(voices=voices, detune=detune, cutoff=cutoff, res=res, a=a, d=d, s=s, r=r, gain=gain)

    def voice(nc):
        o = _opt(nc, opts)
        env = osc.adsr(nc.gate, o["a"], o["d"], o["s"], o["r"], curve=2.5)
        dur = len(env) / SR
        x = osc.supersaw(nc.hz, dur, nc.rng, int(o["voices"]), o["detune"])
        x = osc.fit(x, len(env))
        cut = nc.curve("cutoff", len(env), o["cutoff"])
        return np.stack([svf(c, cut, o["res"], "lp") for c in x]) * env * o["gain"] * (0.6 + 0.4 * nc.vel)
    return voice


def strings_pad(cutoff: float = 2600.0, a: float = 0.35, r: float = 0.9, vib_cents: float = 7.0,
                ensemble: int = 5, gain: float = 0.4):
    """Warm string-ensemble pad: detuned saws with independent slow vibratos, spread
    in stereo, low-passed, with a gentle 'body' formant around 900 Hz."""
    opts = dict(cutoff=cutoff, a=a, r=r, vib_cents=vib_cents, ensemble=ensemble, gain=gain)

    def voice(nc):
        o = _opt(nc, opts)
        env = osc.adsr(nc.gate, o["a"], 0.4, 0.9, o["r"], curve=2.0)
        dur = len(env) / SR
        out = np.zeros((2, len(env)))
        k = int(o["ensemble"])
        for i in range(k):
            det = 2 ** (nc.rng.uniform(-9, 9) / 1200)
            f = osc.vibrato(nc.hz * det, dur, nc.rng.uniform(4.3, 5.6), o["vib_cents"],
                            nc.rng.uniform(0.0, 0.3), nc.rng)
            x = osc.fit(osc.saw(f, dur, start=nc.rng.random()), len(env))
            pan = (i / max(k - 1, 1)) * 1.6 - 0.8
            out[0] += x * np.cos((pan + 1) * np.pi / 4)
            out[1] += x * np.sin((pan + 1) * np.pi / 4)
        out /= np.sqrt(k)
        cut = nc.curve("cutoff", len(env), o["cutoff"])
        y = np.stack([svf(c, cut, 0.6, "lp") for c in out])
        y = y + 0.35 * np.stack([svf(c, 900, 1.5, "bp") for c in y])
        y = np.stack([svf(c, 120, 0.7, "hp") for c in y])
        return y * env * o["gain"] * (0.6 + 0.4 * nc.vel)
    return voice


# ---------------------------------------------------------------- keys

def epiano(bark: float = 0.35, decay: float = 1.6, r: float = 0.25, index: float = 1.8,
           gain: float = 0.5):
    """FM electric piano: 1:1 operator pair (body, index falls with time) + 1:14 'tine'
    pair for the attack bark. Velocity drives brightness."""
    opts = dict(bark=bark, decay=decay, r=r, index=index, gain=gain)

    def voice(nc):
        o = _opt(nc, opts)
        dur = nc.gate + o["r"]
        m = osc.n_of(dur)
        t = np.arange(m) / SR
        tau = o["decay"] * (220.0 / nc.hz) ** 0.35
        amp = np.exp(-t / tau)
        nr = osc.n_of(o["r"])
        amp[-nr:] *= np.linspace(1, 0, nr) ** 2
        idx = o["index"] * (0.4 + nc.vel) * (0.25 + 0.75 * np.exp(-t / 0.35))
        body = osc.fit(osc.fm(nc.hz, dur, 1.0, idx), m)
        tine = osc.fit(osc.fm(nc.hz, dur, 14.0, 1.2 * nc.vel), m) * np.exp(-t / 0.05)
        x = (body + o["bark"] * nc.vel * tine) * amp
        x[:osc.n_of(0.002)] *= np.linspace(0, 1, osc.n_of(0.002))
        return x * o["gain"] * (0.45 + 0.55 * nc.vel)
    return voice


def clav(cutoff: float = 3200.0, decay: float = 0.6, wah: float = 0.0, gain: float = 0.45):
    """Clavinet-like: narrow pulse + saw, bright plucked filter envelope, quick mute at
    key-up with a release 'thunk'. wah > 0 adds a resonant band-pass sweep (auto:'wah')."""
    opts = dict(cutoff=cutoff, decay=decay, wah=wah, gain=gain)

    def voice(nc):
        o = _opt(nc, opts)
        dur = nc.gate + 0.03
        m = osc.n_of(dur)
        t = np.arange(m) / SR
        x = osc.fit(osc.pulse(nc.hz, dur, 0.22), m) + 0.4 * osc.fit(osc.saw(nc.hz * 1.002, dur), m)
        cut = 700 + o["cutoff"] * (0.5 + 0.5 * nc.vel) * np.exp(-t / 0.12)
        y = svf(x, cut, 1.4, "lp")
        y = svf(y, 160, 0.7, "hp")
        w = float(o["wah"])
        if w > 0:
            wc = nc.curve("wah", m, 0.5)
            y = (1 - w) * y + w * 2.0 * svf(y, 400 * 2 ** (3.5 * wc), 3.0, "bp")
        amp = np.exp(-t / o["decay"])
        g = osc.n_of(nc.gate)
        amp[g:] *= np.exp(-np.arange(m - g) / (0.006 * SR))
        amp[:osc.n_of(0.001)] *= np.linspace(0, 1, osc.n_of(0.001))
        thunk = np.zeros(m)
        th = svf(nc.rng.standard_normal(osc.n_of(0.02)), 900, 2, "bp") * osc.perc(0.02, 0.004)
        thunk[g:g + len(th)] = th[:max(0, min(len(th), m - g))]
        return (y * amp + 0.15 * thunk) * o["gain"] * (0.5 + 0.5 * nc.vel)
    return voice


_DRAWBAR_RATIOS = (0.5, 1.5, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 8.0)


def organ(drawbars: str = "888000000", click: float = 0.3, perc: float = 0.0, perc_harm: int = 3,
          r: float = 0.02, gain: float = 0.3):
    """Tonewheel organ: nine sine drawbars ('888000000' = 16' 5 1/3' 8' 4' 2 2/3' 2'
    1 3/5' 1 1/3' 1'; each step -3 dB), key click, optional decaying percussion on the
    2nd or 3rd harmonic. Add fx.rotary() on the stem for the Leslie swirl."""
    opts = dict(drawbars=drawbars, click=click, perc=perc, perc_harm=perc_harm, r=r, gain=gain)

    def voice(nc):
        o = _opt(nc, opts)
        env = osc.adsr(nc.gate, 0.004, 0.01, 1.0, o["r"], curve=1.0)
        dur = len(env) / SR
        t = np.arange(len(env)) / SR
        x = np.zeros(len(env))
        for ratio, lvl in zip(_DRAWBAR_RATIOS, o["drawbars"]):
            lv = int(lvl)
            if lv and nc.hz * ratio < SR * 0.45:
                x += 10 ** ((lv - 8) * 3 / 20) * np.sin(2 * np.pi * nc.hz * ratio * t + ratio)
        x /= 3.0
        if o["perc"]:
            x += o["perc"] * np.sin(2 * np.pi * nc.hz * o["perc_harm"] * t) * np.exp(-t / 0.25)
        if o["click"] and not nc.legato:
            c = svf(nc.rng.standard_normal(osc.n_of(0.006)), 2500, 1.0, "bp") * osc.perc(0.006, 0.0015)
            x[:len(c)] += o["click"] * c
        return x * env * o["gain"]
    return voice


def bell(ratio: float = 3.5, index: float = 2.5, decay: float = 2.2, gain: float = 0.35):
    """FM bell / glockenspiel / celesta (ratio 3.5 bell, 1.0 soft mallet)."""
    opts = dict(ratio=ratio, index=index, decay=decay, gain=gain)

    def voice(nc):
        o = _opt(nc, opts)
        tau = o["decay"] * (440 / nc.hz) ** 0.3
        dur = min(tau * 7.0, 12.0)               # ~ -60 dB at the end (or faded if capped)
        t = osc.t_axis(dur)
        x = osc.fm(nc.hz, dur, o["ratio"], o["index"] * nc.vel * np.exp(-t / (o["decay"] * 0.3)))
        x *= osc.perc(dur, tau, 0.001) * np.minimum(1.0, 4.0 * (1 - t / dur))
        return x * o["gain"] * (0.4 + 0.6 * nc.vel)
    return voice
