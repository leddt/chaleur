"""Leads, brass section, bowed fiddle, plucks/arps, and one-shot FX (risers, impacts).

Note voices follow the synths.py conventions (factory -> voice(nc), note.p
overrides). Riser/impact helpers return stereo one-shots to drop on the grid
with Ctx.place(x, beat).
"""
from __future__ import annotations

import numpy as np

import osc
from recur import SR, svf
from synths import _freq, _opt, karplus


def _bend_in(nc, m: int, cents: float, ms: float) -> np.ndarray:
    """Pitch-scoop multiplier: starts `cents` off, settles in ~ms."""
    if nc.legato or not cents:
        return np.ones(m)
    t = np.arange(m) / SR
    return 2 ** (cents * np.exp(-t / (ms / 1000 / 3)) / 1200)


def synth_lead(wave: str = "saw", detune: float = 7.0, cutoff: float = 3800.0, res: float = 0.9,
               env_amt: float = 2500.0, a: float = 0.01, d: float = 0.3, s: float = 0.8,
               r: float = 0.15, vib_cents: float = 16.0, vib_rate: float = 5.6,
               vib_delay: float = 0.2, glide: float = 0.07, drive: float = 1.3, gain: float = 0.4):
    """Two-oscillator mono lead (saw/square/pulse), delayed vibrato, glide (play with
    legato=True), resonant low-pass with envelope (auto: 'cutoff')."""
    opts = dict(wave=wave, detune=detune, cutoff=cutoff, res=res, env_amt=env_amt, a=a, d=d, s=s,
                r=r, vib_cents=vib_cents, vib_rate=vib_rate, vib_delay=vib_delay, glide=glide,
                drive=drive, gain=gain)

    def voice(nc):
        o = _opt(nc, opts)
        env = osc.adsr(nc.gate, 0.002 if nc.legato else o["a"], o["d"], o["s"], o["r"])
        m = len(env)
        dur = m / SR
        f = np.asarray(_freq(nc, dur, o["glide"])) * np.ones(m)
        f = osc.vibrato(f, dur, o["vib_rate"], o["vib_cents"], 0.0 if nc.legato else o["vib_delay"], nc.rng)
        gen = {"saw": osc.saw, "square": osc.square}.get(o["wave"], lambda ff, dd, start=0.0: osc.pulse(ff, dd, 0.3, start))
        det = 2 ** (o["detune"] / 1200)
        x = gen(f, dur, start=nc.rng.random()) + 0.7 * gen(f * det, dur, start=nc.rng.random())
        t = np.arange(m) / SR
        cut = nc.curve("cutoff", m, o["cutoff"]) + (0 if nc.legato else o["env_amt"] * nc.vel * np.exp(-t / 0.15))
        y = svf(x, np.clip(cut, 50, 18000), o["res"], "lp")
        return np.tanh(o["drive"] * y * env) / np.tanh(o["drive"]) * o["gain"] * (0.6 + 0.4 * nc.vel)
    return voice


def brass(players: int = 4, spread_cents: float = 9.0, cutoff: float = 500.0, bright: float = 3800.0,
          a: float = 0.045, r: float = 0.18, scoop: float = -45.0, breath: float = 0.12,
          vib_cents: float = 10.0, gain: float = 0.32):
    """Brass section: per player a saw whose low-pass opens with the amplitude
    (the 'blat'), a pitch scoop into the note, breath noise and late vibrato; players
    are detuned, time-offset by a few ms and spread in stereo. players=1: solo horn."""
    opts = dict(players=players, spread_cents=spread_cents, cutoff=cutoff, bright=bright, a=a, r=r,
                scoop=scoop, breath=breath, vib_cents=vib_cents, gain=gain)

    def voice(nc):
        o = _opt(nc, opts)
        k = int(o["players"])
        env0 = osc.adsr(nc.gate, o["a"], 0.25, 0.75, o["r"], curve=2.0)
        m = len(env0) + osc.n_of(0.015)
        out = np.zeros((2, m))
        for i in range(k):
            off = 0 if k == 1 else osc.n_of(nc.rng.uniform(0, 0.012))
            env = np.zeros(m)
            env[off:off + len(env0)] = env0[:m - off]
            dur = m / SR
            det = 2 ** (nc.rng.uniform(-1, 1) * o["spread_cents"] / 1200)
            f = nc.hz * det * _bend_in(nc, m, o["scoop"] * nc.rng.uniform(0.7, 1.2), 60)
            f = osc.vibrato(f, dur, nc.rng.uniform(4.8, 5.8), o["vib_cents"], 0.35, nc.rng)
            x = osc.saw(f, dur, start=nc.rng.random())
            cut = o["cutoff"] + o["bright"] * (0.35 + 0.65 * nc.vel) * env ** 1.6
            y = svf(x, cut, 0.75, "lp")
            y += o["breath"] * svf(nc.rng.standard_normal(m), 1600, 1.2, "bp") * env ** 2
            y = np.tanh(1.5 * y * env)
            pan = 0.0 if k == 1 else (i / (k - 1)) * 1.2 - 0.6
            out[0] += y * np.cos((pan + 1) * np.pi / 4)
            out[1] += y * np.sin((pan + 1) * np.pi / 4)
        return out / np.sqrt(k) * o["gain"] * (0.55 + 0.45 * nc.vel) * 1.4
    return voice


# Violin body: (centre Hz, gain, q) resonances added as parallel band-passes.
_BODY = ((280, 0.9, 4.0), (470, 0.7, 5.0), (1050, 0.35, 3.0), (2600, 0.8, 1.6), (4200, 0.35, 2.5))


def fiddle(vib_cents: float = 22.0, vib_rate: float = 6.0, vib_delay: float = 0.16,
           bow_noise: float = 0.22, scoop: float = -30.0, a: float = 0.05, r: float = 0.12,
           glide: float = 0.035, brightness: float = 6500.0, gain: float = 0.45):
    """Bowed fiddle: saw (Helmholtz stick-slip) with delayed vibrato, pitch scoop,
    bow-pressure envelope (swell + accent), scratchy bow noise at the attack, violin
    body resonances. p['grace'] = semitones of a quick grace note (e.g. 2 = from above),
    p['bow'] = -1..1 shape (< 0 accent-decay, > 0 swell). Play with legato=True for
    slurs (glide + no re-attack)."""
    opts = dict(vib_cents=vib_cents, vib_rate=vib_rate, vib_delay=vib_delay, bow_noise=bow_noise,
                scoop=scoop, a=a, r=r, glide=glide, brightness=brightness, gain=gain, grace=0.0, bow=0.0)

    def voice(nc):
        o = _opt(nc, opts)
        env = osc.adsr(nc.gate, 0.012 if nc.legato else o["a"], 0.15, 0.85, o["r"], curve=2.5)
        m = len(env)
        dur = m / SR
        t = np.arange(m) / SR
        bow = float(o["bow"])
        shape = 1 + bow * np.clip(t / max(nc.gate, 0.05), 0, 1) - (0.3 * np.exp(-t / 0.08) * (bow < 0))
        env = env * np.clip(shape, 0.2, 2.0) / (1 + max(bow, 0))
        f = np.asarray(_freq(nc, dur, o["glide"])) * np.ones(m) * _bend_in(nc, m, o["scoop"], 45)
        if o["grace"]:
            g = osc.n_of(min(0.045, nc.gate * 0.4))
            f[:g] *= 2 ** (o["grace"] / 12)
        f = osc.vibrato(f, dur, o["vib_rate"] * nc.rng.uniform(0.95, 1.05), o["vib_cents"],
                        0.0 if nc.legato else o["vib_delay"], nc.rng)
        x = osc.saw(f, dur, start=nc.rng.random()) + 0.15 * osc.pulse(f, dur, 0.4)
        noise = nc.rng.standard_normal(m)
        bow_n = svf(noise, 3000, 0.8, "bp") * (0.5 * env + (0 if nc.legato else 1.5 * np.exp(-t / 0.03)))
        x = x * (1 + 0.05 * svf(noise, 400, 0.7, "lp"))      # stick-slip jitter
        x = x + o["bow_noise"] * bow_n
        y = svf(x, 190, 0.7, "hp")
        y = y + sum(g * svf(y, fc, q, "bp") for fc, g, q in _BODY)
        y = svf(y, o["brightness"] * (0.7 + 0.3 * nc.vel), 0.7, "lp")
        return y * env * o["gain"] * 0.5 * (0.55 + 0.45 * nc.vel)
    return voice


def pluck(wave: str = "saw", cutoff: float = 5000.0, decay: float = 0.25, res: float = 1.0,
          ks: float = 0.0, r: float = 0.1, gain: float = 0.4):
    """Arp/pluck synth: oscillator into a fast-closing low-pass (auto: 'cutoff' sets the
    peak), short amp decay. ks > 0 blends in a Karplus-Strong string (guitar-ish)."""
    opts = dict(wave=wave, cutoff=cutoff, decay=decay, res=res, ks=ks, r=r, gain=gain)

    def voice(nc):
        o = _opt(nc, opts)
        dur = nc.gate + o["r"] + o["decay"]
        m = osc.n_of(dur)
        t = np.arange(m) / SR
        gen = osc.square if o["wave"] == "square" else osc.saw
        x = osc.fit(gen(nc.hz, dur, start=nc.rng.random()), m)
        peak = nc.curve("cutoff", m, o["cutoff"]) * (0.4 + 0.6 * nc.vel)
        y = svf(x, 150 + peak * np.exp(-t / (o["decay"] * 0.5)), o["res"], "lp")
        if o["ks"]:
            s = karplus(nc.hz, dur, nc.rng, o["decay"] * 4, 0.6, 0.15)
            y = (1 - o["ks"]) * y + o["ks"] * 2.0 * osc.fit(s, m)
        amp = osc.perc(dur, o["decay"], 0.001)
        g = osc.n_of(nc.gate)
        amp[g:] *= np.exp(-np.arange(m - g) / (o["r"] / 3 * SR))
        return y * amp * o["gain"] * (0.5 + 0.5 * nc.vel)
    return voice


# ---------------------------------------------------------------- one-shot FX

def riser(rng, seconds: float, f0: float = 300.0, f1: float = 6000.0, tone_hz: float | None = None,
          gain: float = 0.4) -> np.ndarray:
    """Noise sweep (band-pass climbing f0 -> f1, crescendo), optional rising saw an
    octave over `seconds`. Stereo (2, n); place so it ends on the downbeat."""
    n = osc.n_of(seconds)
    u = np.linspace(0, 1, n)
    cut = f0 * (f1 / f0) ** (u ** 1.5)
    out = []
    for ch in range(2):
        x = svf(rng.standard_normal(n), cut, 1.8, "bp") * u ** 2
        if tone_hz:
            x += 0.25 * osc.saw(tone_hz * 2 ** u, seconds, start=rng.random()) * u ** 3
        out.append(x)
    y = np.stack(out)
    y[:, -osc.n_of(0.01):] *= np.linspace(1, 0, osc.n_of(0.01))
    return y * gain


def downlifter(rng, seconds: float, f0: float = 5000.0, f1: float = 200.0, gain: float = 0.35) -> np.ndarray:
    n = osc.n_of(seconds)
    u = np.linspace(0, 1, n)
    cut = f0 * (f1 / f0) ** u
    return np.stack([svf(rng.standard_normal(n), cut, 1.5, "bp") * (1 - u) ** 2 for _ in range(2)]) * gain


def impact(rng, seconds: float = 2.5, f0: float = 110.0, f1: float = 32.0, gain: float = 0.9) -> np.ndarray:
    """Cinematic hit: sub boom with pitch drop + noise crack + short metallic shimmer."""
    t = osc.t_axis(seconds)
    f = f1 + (f0 - f1) * np.exp(-t / 0.08)
    boom = np.tanh(2.0 * osc.sine(f, seconds) * np.exp(-t / (seconds * 0.15)))
    out = []
    for ch in range(2):
        crack = svf(rng.standard_normal(len(t)), 1800, 0.6, "hp") * np.exp(-t / 0.06)
        shimmer = sum(np.sin(2 * np.pi * rng.uniform(1500, 6000) * t) for _ in range(8)) / 8 * np.exp(-t / 0.25)
        out.append(boom + 0.5 * crack + 0.15 * shimmer)
    y = np.stack(out) * np.linspace(1, 0, len(t)) ** 0.5
    y[:, :osc.n_of(0.001)] *= np.linspace(0, 1, osc.n_of(0.001))
    return y * gain
