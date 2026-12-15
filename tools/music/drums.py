"""Synthesized drum kit. Parts use GM drum keys as pitches (so the same Part can
also be rendered by FluidSynth's GM kits, see gm.py); `kit()` maps each key to a
piece recipe. Per-note params (note.p) override piece options, e.g.
Note(..., p={'tune': -2, 'decay': 0.6}).

Pieces (name -> GM key): stomp 35, kick 36, rim 37, snare 38, clap 39, snare2 40,
tom_lo 41, chh 42, tom_mid 45, phh 44, ohh 46, tom_hi 48, crash 49, ride 51,
ride_bell 53, tamb 54, cowbell 56, shaker 70, spoons 75 (claves key).
`stomp` is the Québécois "podorythmie" foot (heel thump on a wooden floor).
"""
from __future__ import annotations

from functools import lru_cache

import numpy as np

import osc
from recur import SR, svf
from engine import pan_mono
from seq import Note, Part, steps

KEYS = {"stomp": 35, "kick": 36, "rim": 37, "snare": 38, "clap": 39, "snare2": 40,
        "tom_lo": 41, "chh": 42, "phh": 44, "tom_mid": 45, "ohh": 46, "tom_hi": 48,
        "crash": 49, "ride": 51, "ride_bell": 53, "tamb": 54, "cowbell": 56,
        "shaker": 70, "spoons": 75}
NAMES = {v: k for k, v in KEYS.items()}
PANS = {"chh": 0.25, "phh": 0.25, "ohh": 0.3, "ride": -0.35, "ride_bell": -0.35, "crash": -0.3,
        "tom_hi": 0.3, "tom_mid": 0.0, "tom_lo": -0.3, "shaker": 0.45, "tamb": -0.45,
        "cowbell": 0.2, "spoons": 0.15, "rim": 0.1}
_808 = np.array([205.3, 304.4, 369.6, 522.7, 540.0, 800.0])   # metallic square bank ratios


def kick(rng, vel=1.0, tune=0.0, decay=0.42, f0=160.0, f1=48.0, pitch_tau=0.032, click=0.6,
         drive=1.6, **_):
    """Sine with exponential pitch drop + click transient + soft drive."""
    k = 2 ** (tune / 12)
    dur = decay * 3.6
    t = osc.t_axis(dur)
    f = (f1 + (f0 - f1) * np.exp(-t / pitch_tau)) * k
    body = osc.sine(f, dur) * osc.perc(dur, decay * 0.55, 0.0015)
    cl = svf(osc.white(rng, 0.006), 3500, 0.8, "hp") * osc.perc(0.006, 0.0015)
    cl = np.pad(cl, (0, len(body) - len(cl))) + 0.4 * osc.sine(f0 * 6 * k, dur) * osc.perc(dur, 0.003)
    x = body + click * 0.35 * cl
    return np.tanh(drive * x * (0.5 + 0.5 * vel)) / np.tanh(drive)


def stomp(rng, vel=1.0, tune=0.0, decay=0.16, flam=0.0, room=0.5, **_):
    """Foot on a wooden floor: damped 70-110 Hz boom + boxy 'knock' band + board rattle.
    flam > 0 adds a lighter toe tap `flam` seconds after the heel."""
    k = 2 ** (tune / 12)
    dur = max(0.55, decay * 6.5)
    t = osc.t_axis(dur)
    f = (75 + 55 * np.exp(-t / 0.02)) * k * rng.uniform(0.96, 1.04)
    boom = osc.sine(f, dur) * osc.perc(dur, decay, 0.002)
    knock = svf(osc.white(rng, dur), 420 * k * rng.uniform(0.9, 1.1), 2.2, "bp") * osc.perc(dur, 0.035, 0.001)
    wood = svf(osc.white(rng, dur), 1800, 4.0, "bp") * osc.perc(dur, 0.012, 0.0005)
    rattle = svf(osc.white(rng, dur), 230, 6.0, "bp") * osc.perc(dur, 0.09 * room + 0.01, 0.004)
    x = 1.0 * boom + 0.9 * knock + 0.25 * wood + 0.5 * rattle
    if flam:
        d = int(flam * SR)
        if d:
            x[d:] += 0.45 * x[:-d]
    return np.tanh(1.3 * x * (0.45 + 0.55 * vel))


def snare(rng, vel=1.0, tune=0.0, decay=0.17, tone=0.55, snap=0.8, **_):
    """Two pitched shell modes + band-passed noise wires."""
    k = 2 ** (tune / 12)
    dur = decay * 4.0
    t = osc.t_axis(dur)
    drop = 1 + 0.25 * np.exp(-t / 0.01)
    shell = (osc.sine(185 * k * drop, dur) + 0.6 * osc.sine(330 * k * drop, dur)) * osc.perc(dur, 0.05)
    nz = osc.white(rng, dur)
    wires = svf(svf(nz, 1800, 0.7, "hp"), 7500, 0.7, "lp") * osc.perc(dur, decay * 0.6)
    crack = svf(nz, 3200, 1.2, "bp") * osc.perc(dur, 0.008)
    x = tone * shell + (1 - tone * 0.5) * wires + snap * crack
    return np.tanh(1.4 * x * (0.35 + 0.65 * vel)) * 0.9


def clap(rng, vel=1.0, tune=0.0, decay=0.22, spread=0.011, **_):
    """Four staggered noise bursts then a diffuse tail, band-passed around 1.2 kHz."""
    k = 2 ** (tune / 12)
    dur = decay * 2.5
    n = osc.n_of(dur)
    env = np.zeros(n)
    for i in range(4):
        s = int(i * spread * SR * rng.uniform(0.8, 1.2))
        e = osc.perc(dur, 0.006 if i < 3 else decay * 0.45)
        env[s:] += e[:n - s] * (0.8 if i < 3 else 1.0)
    x = svf(osc.white(rng, dur), 1250 * k, 1.4, "bp") * env
    x += 0.3 * svf(osc.white(rng, dur), 3000 * k, 0.7, "hp") * env
    return x * (0.4 + 0.6 * vel)


def rim(rng, vel=1.0, tune=0.0, **_):
    k = 2 ** (tune / 12)
    dur = 0.08
    x = osc.sine(520 * k, dur) * osc.perc(dur, 0.012) + 0.8 * svf(osc.white(rng, dur), 1700 * k, 3.0, "bp") * osc.perc(dur, 0.006)
    return x * (0.4 + 0.6 * vel)


def _metal(rng, dur, scale=1.0):
    phases = rng.random(6)
    return sum(osc.square(f * scale, dur, start=p) for f, p in zip(_808, phases)) / 6


def hat(rng, vel=1.0, tune=0.0, decay=0.045, open_=False, cut=None, **_):
    """808-style square bank + noise, high-passed. cut (s) chokes an open hat."""
    k = 2 ** (tune / 12)
    d = (0.32 if open_ else decay)
    dur = 6.5 * d if cut is None else min(cut + 0.04, 6.5 * d)
    m = _metal(rng, dur, 1.6 * k) + 0.6 * osc.white(rng, dur)
    m = svf(svf(m, 7000, 0.8, "hp"), 10500, 0.9, "peak") * 0.5
    env = osc.perc(dur, d, 0.0005)
    if cut is not None:
        c = int(cut * SR)
        env[c:] *= np.exp(-np.arange(len(env) - c) / (0.006 * SR))
    return 0.8 * m * env * (0.3 + 0.7 * vel)


@lru_cache(maxsize=64)
def _cloud(kind: str, decay: float, k: float, variant: int) -> np.ndarray:
    """Inharmonic partial bank (cached: 4 variants per setting keep long ride patterns fast)."""
    rng = np.random.default_rng([variant, int(decay * 1000), int(k * 1000), len(kind)])
    t = osc.t_axis(decay * 5.0)
    nparts = 28 if kind != "bell" else 8
    fr = rng.uniform(320, 9000, nparts) * k if kind != "bell" else np.array([1, 1.48, 2.11, 2.73, 3.42, 4.1, 5.2, 6.3]) * 690 * k
    amps = rng.uniform(0.3, 1.0, nparts) / np.sqrt(fr / 500)
    return sum(a * np.sin(2 * np.pi * f * t + rng.random() * 6.28) * np.exp(-t / (decay * rng.uniform(0.3, 1.0)))
               for f, a in zip(fr, amps)) / np.sqrt(nparts)


def cymbal(rng, vel=1.0, tune=0.0, decay=1.8, kind="crash", **_):
    """Inharmonic partial cloud + filtered noise. kind: crash, ride, bell."""
    k = 2 ** (tune / 12)
    dur = decay * 5.0
    part = _cloud(kind, float(decay), float(k), int(rng.integers(4)))
    nz = svf(osc.white(rng, dur), 5000 if kind == "crash" else 7000, 0.7, "hp")
    nz *= osc.perc(dur, decay * (0.45 if kind == "crash" else 0.12), 0.002)
    ping = svf(osc.white(rng, dur), 5200 * k, 3, "bp") * osc.perc(dur, 0.01) if kind != "crash" else 0
    x = {"crash": 0.7 * part + 0.8 * nz, "ride": 0.9 * part + 0.25 * nz + 0.6 * ping,
         "bell": 1.0 * part + 0.1 * nz + 0.5 * ping}[kind]
    x = svf(x, 350, 0.7, "hp") * osc.perc(dur, dur * 0.4, 0.001 if kind != "crash" else 0.004)
    return x * (0.35 + 0.65 * vel) * (0.4 if kind == "crash" else 0.75)


def tom(rng, vel=1.0, tune=0.0, f=110.0, decay=0.3, **_):
    k = 2 ** (tune / 12)
    dur = decay * 6.5
    t = osc.t_axis(dur)
    fr = f * k * (1 + 0.5 * np.exp(-t / 0.02))
    x = osc.sine(fr, dur) * osc.perc(dur, decay) + 0.25 * osc.sine(fr * 1.6, dur) * osc.perc(dur, decay * 0.4)
    x += 0.2 * svf(osc.white(rng, dur), f * 8, 1.0, "bp") * osc.perc(dur, 0.02)
    return np.tanh(1.5 * x * (0.4 + 0.6 * vel))


def shaker(rng, vel=1.0, decay=0.06, attack=0.018, **_):
    """Band-passed noise with a bead-swell attack."""
    dur = attack + decay * 6.5
    env = osc.perc(dur, decay, attack)
    x = svf(svf(osc.white(rng, dur), 4800, 0.7, "hp"), 8500, 1.2, "peak") * env
    grains = (rng.random(len(x)) < 0.015) * rng.standard_normal(len(x))
    return (x + 0.4 * svf(grains, 6000, 2, "bp") * env) * 0.3 * (0.3 + 0.7 * vel)


def tamb(rng, vel=1.0, decay=0.14, **_):
    """Jingles: inharmonic high partials struck by a few jittered micro-hits."""
    dur = decay * 3
    t = osc.t_axis(dur)
    fr = rng.uniform(3500, 9500, 10)
    ring = sum(np.sin(2 * np.pi * f * t + rng.random() * 6.28) for f in fr) / 10
    hits = np.zeros(len(t))
    for _ in range(5):
        i = int(rng.uniform(0, 0.025) * SR)
        hits[i:] += rng.uniform(0.4, 1.0) * np.exp(-np.arange(len(t) - i) / (decay * 0.5 * SR))
    nz = svf(osc.white(rng, dur), 6000, 0.7, "hp")
    return (0.7 * ring + 0.5 * nz) * hits / 6.0 * (0.3 + 0.7 * vel)


def cowbell(rng, vel=1.0, tune=0.0, **_):
    k = 2 ** (tune / 12)
    dur = 0.4
    x = osc.square(540 * k, dur) + osc.square(800 * k, dur)
    return svf(x, 900 * k, 2.5, "bp") * osc.perc(dur, 0.09, 0.001) * 0.6 * (0.4 + 0.6 * vel)


def spoons(rng, vel=1.0, tune=0.0, **_):
    """Two quick metal-on-metal clacks (Québécois 'cuillères')."""
    k = 2 ** (tune / 12)
    dur = 0.12
    t = osc.t_axis(dur)
    one = sum(np.sin(2 * np.pi * f * k * t) for f in (2300, 3900, 5600)) * np.exp(-t / 0.01)
    one += 0.8 * svf(osc.white(rng, dur), 3000 * k, 2.0, "bp") * np.exp(-t / 0.004)
    d = int(rng.uniform(0.008, 0.016) * SR)
    x = one.copy()
    x[d:] += 0.6 * one[:-d]
    return x * 0.35 * (0.35 + 0.65 * vel)


_RECIPES = {
    "kick": kick, "stomp": stomp, "snare": snare, "snare2": lambda r, **k: snare(r, tone=0.3, **{"tune": 2, **k}),
    "clap": clap, "rim": rim, "chh": hat, "phh": lambda r, **k: hat(r, decay=0.03, **k),
    "ohh": lambda r, **k: hat(r, open_=True, **k), "crash": cymbal,
    "ride": lambda r, **k: cymbal(r, kind="ride", **{"decay": 1.4, **k}), "ride_bell": lambda r, **k: cymbal(r, kind="bell", **{"decay": 1.4, **k}),
    "tom_lo": lambda r, **k: tom(r, f=82, **k), "tom_mid": lambda r, **k: tom(r, f=110, **k),
    "tom_hi": lambda r, **k: tom(r, f=150, **k), "shaker": shaker, "tamb": tamb,
    "cowbell": cowbell, "spoons": spoons,
}


def kit(levels: dict | None = None, **piece_opts):
    """Drum voice for Ctx.play. levels: {piece: gain}; piece_opts: {piece: {opt: value}},
    e.g. kit(levels={'chh': 0.6}, kick={'decay': 0.5, 'drive': 2.2})."""
    levels = levels or {}

    def voice(nc):
        name = NAMES.get(int(round(nc.note.pitch)), "rim")
        opts = {**piece_opts.get(name, {}), **{k: v for k, v in nc.p.items() if k not in ("pan", "cut")}}
        if "cut" in nc.p:
            opts["cut"] = nc.p["cut"] * nc.beat_s
        x = _RECIPES[name](nc.rng, vel=nc.vel, **opts)
        return pan_mono(x * levels.get(name, 1.0), nc.p.get("pan", PANS.get(name, 0.0)))
    return voice


def choke(part: Part, open_keys=(46,), by_keys=(42, 44), loop_beats: float | None = None) -> Part:
    """Open hats are cut by the next closed/pedal hat (sets p['cut'] in beats)."""
    closers = sorted(n.start for n in part if int(n.pitch) in by_keys)
    out = Part()
    for n in part:
        n2 = Note(n.start, n.dur, n.pitch, n.vel, dict(n.p))
        if int(n.pitch) in open_keys and closers:
            nxt = [c for c in closers if c > n.start + 1e-6]
            if not nxt and loop_beats:
                nxt = [closers[0] + loop_beats]
            if nxt:
                n2.p["cut"] = nxt[0] - n.start
        out.append(n2)
    return out


def pattern(rows: dict[str, str], unit: float = 0.25, vel: float = 1.0, start: float = 0.0,
            loop_beats: float | None = None) -> Part:
    """Drum step grid: pattern({'kick': 'X...x...', 'chh': 'x.x.x.x.'}) -> one Part
    (GM keys as pitches), open hats choked by closed hats."""
    out = Part()
    for name, pat in rows.items():
        out += steps(pat, KEYS[name], unit, vel, start)
    return choke(out.sorted(), loop_beats=loop_beats)
