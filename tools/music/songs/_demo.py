"""Toolkit demo: exercises every instrument family, FluidSynth, automation, ducking and
loop-safe effects. Renders to build/music/_demo/ only (scratch, never shipped).

    python3 tools/music/render.py _demo --png
"""
import numpy as np

from seq import Curve, Part, arp, chords, line, steps
import drums
import fx
import leads
import synths

META = {
    "id": "_demo", "title_fr": "Démo de la boîte à outils", "theme": "test de la chaîne",
    "bpm": 126, "key": "A minor", "bars": 8, "beats_per_bar": 4, "seed": 7,
    "default_context": "menu", "transition_s": 1.0,
}
PROG = ["Am", "F", "C", "G", "Am", "F", "G", "E7"]
LOOP = 32.0   # beats

# Shared material (module level, deterministic): the kick drives the sidechain.
KICK = steps("x...x...x...x..." * 7 + "x...x...x.x.x...", 36)


def _duck(ctx, depth=-7.0):
    return fx.duck(ctx.n, ctx.grid, [n.start for n in KICK], depth, release_beats=0.45, loop_beats=LOOP)


def drums_stem(ctx):
    bar = {
        "snare": "....x.......x..o",
        "clap": "....x.......x...",
        "chh": "x.xox.xox.xox.xo",
        "ohh": "..............x.",
        "shaker": "xoxoxoxoxoxoxoxo",
        "stomp": "x..ox..ox..ox..o",
    }
    part = drums.pattern(bar, loop_beats=LOOP).repeat(8, 4) + KICK
    part += drums.pattern({"crash": "x"}) + drums.pattern({"tom_hi": "x.x.", "tom_mid": "....x.x.",
                                                           "tom_lo": "........x.x.x..."}, start=28)
    part += drums.pattern({"tamb": "....x.......x..."}).repeat(4, 8).shift(4)
    part = part.swing(0.25).humanize(ctx.rng("drums"), ctx.grid, ms=4, vel=0.05)
    kit = drums.kit(levels={"chh": 0.5, "shaker": 0.35, "stomp": 0.8, "tamb": 0.4, "ohh": 0.5},
                    kick={"decay": 0.45, "drive": 2.0})
    x = ctx.play(part, kit, "drums")
    ride = ctx.gm(drums.pattern({"ride": "x.xxx.xxx.xxx.xx"}).repeat(8, 4).vel(0.5), drums=True, kit="jazz")
    x = x + 0.5 * ride
    return ctx.fx(x, lambda y: fx.saturate(fx.compress(y, -16, 3, 8, 90, 3, mix=0.6), 3, 0.3))


def bass_stem(ctx):
    roots = [ctx.key.degree(d, octave=-1) for d in (1, 6, 3, 7, 1, 6, 7, 5)]
    part = sum((steps("x..x..x.x..x.x-.", [r, r, r + 12, r, r, r + 7, r + 12], start=4 * i)
                for i, r in enumerate(roots)), start=Part())
    acid = synths.analog_bass("saw", cutoff=180, env_amt=1400, res=1.6, glide=0.05)
    x = ctx.play(part.humanize(ctx.rng("bass"), ctx.grid, ms=2, vel=0.04), acid, "bass", legato=True,
                 auto={"cutoff": Curve([(0, 140), (16, 420), (32, 140)], "exp")})
    sub = ctx.play(part.where(lambda n: n.vel > 0.5).transpose(-12), synths.sub_bass(), "sub")
    return ctx.fx((x + 0.7 * sub) * _duck(ctx), lambda y: fx.mono_below(fx.compress(y, -14, 4, 5, 80)))


def keys_stem(ctx):
    ep = ctx.play(chords(PROG, 4, 4, rhythm="x..x..x...x..x..", vel=0.6).humanize(ctx.rng("ep"), ctx.grid, 6),
                  synths.epiano(), "ep")
    clav = ctx.play(steps("..x...x...x.x..." * 8, [69, 72, 76, 72], vel=0.7), synths.clav(wah=0.6), "clav",
                    auto={"wah": Curve([(0, 0.1), (8, 0.9), (16, 0.1)], "smooth")})
    org = ctx.play(chords(PROG, 4, 3, vel=0.5), synths.organ("886400000", perc=0.2), "organ")
    org = ctx.fx(org, lambda y: fx.rotary(y, ctx.seconds, 6.0))
    x = ep + 0.6 * fx.haas(clav, 9) + 0.5 * org
    return ctx.fx(fx.autopan(x, 0.5, 0.3, ctx.seconds), lambda y: fx.reverb(fx.chorus(y, ctx.seconds), 0.5, wet=0.2))


def pad_stem(ctx):
    saw = ctx.play(chords(PROG, 4, 3, vel=0.6, center=57), synths.supersaw_pad(), "saw",
                   auto={"cutoff": Curve([(0, 700), (24, 4000), (32, 700)], "exp")})
    strings = ctx.play(chords(PROG, 4, 4, vel=0.5, center=69), synths.strings_pad(), "str")
    ir = fx.make_ir(ctx.rng("ir"), 2.8)
    return ctx.fx((saw + strings) * _duck(ctx, -4), lambda y: fx.conv_reverb(y, ir, 0.35))


def lead_stem(ctx):
    k = ctx.key
    tune = line("5/0.5 1'/0.5 b3'/0.5 1'/0.5 5/1 4/0.5 b3/0.5 2/0.5 b3/0.5 4/0.5 5/1.5 r/2 "
                "8/0.5 7/0.5 5/0.5 4/0.5 5/2 r/2 3/0.5 4/0.5 5/1 7/1 8/3 r/1", k, octave=1, vel=0.8)
    tune = tune.repeat(2, 16)
    tune[0].p["grace"] = 2
    fid = ctx.play(tune.legato(0.02), leads.fiddle(), "fiddle", legato=True)
    acc = ctx.gm(tune.transpose(-12).vel(0.8), program="accordion", cc={11: Curve([(0, 80), (16, 120), (32, 80)])})
    plk = ctx.play(arp(PROG, "0121", 0.25, 4, 5, vel=0.5), leads.pluck(ks=0.4), "arp")
    lead = ctx.play(line("8/4 7/4 5/8 8/4 9/4 7/8", k, octave=1).vel(0.5), leads.synth_lead(), "lead", legato=True)
    x = fid + 0.45 * acc + 0.35 * fx.width(plk, 1.6) + 0.25 * lead
    return ctx.fx(x, lambda y: fx.reverb(fx.delay(y, ctx.grid, 0.75, 0.35, 0.2), 0.6, wet=0.18))


def brass_stem(ctx):
    stabs = chords(["Am", "F", "G", "E"], 8, 4, rhythm="x.....x.........", vel=0.9, center=64)
    x = ctx.play(stabs, leads.brass(), "brass")
    x += 0.5 * ctx.gm(stabs.transpose(-12), program="brass_section")
    x = ctx.place(leads.riser(ctx.rng("riser"), ctx.grid.bar_s * 2, tone_hz=220), LOOP, end=True, out=x)
    x = ctx.place(leads.impact(ctx.rng("impact")), 0, out=x)
    x = ctx.place(leads.downlifter(ctx.rng("down"), 2.0), 16, out=x)
    bells = ctx.play(line("5'/1 3'/1 1'/2", ctx.key, octave=1).shift(28), synths.bell(), "bell")
    return ctx.fx(x + 0.4 * bells, lambda y: fx.limit(fx.eq(y, 200, -2, 6000, 2), -3))


STEMS = {"drums": drums_stem, "bass": bass_stem, "keys": keys_stem, "pad": pad_stem,
         "lead": lead_stem, "brass": brass_stem}

MIXES = {
    "menu":       {"drums": 0.5, "bass": 0.7, "keys": 0.9, "pad": 0.8, "lead": 0.6, "brass": 0.0},
    "lobby":      {"drums": 0.2, "bass": 0.5, "keys": 0.8, "pad": 1.0, "lead": 0.0, "brass": 0.0},
    "garage":     {"drums": 0.5, "bass": 0.6, "keys": 1.0, "pad": 0.6, "lead": 0.3, "brass": 0.0},
    "race_calm":  {"drums": 0.6, "bass": 0.8, "keys": 0.7, "pad": 0.6, "lead": 0.4, "brass": 0.0},
    "race_tense": {"drums": 1.0, "bass": 1.0, "keys": 0.6, "pad": 0.4, "lead": 0.8, "brass": 0.6},
    "final_lap":  {"drums": 1.0, "bass": 1.0, "keys": 0.7, "pad": 0.5, "lead": 1.0, "brass": 1.0},
    "podium":     {"drums": 0.6, "bass": 0.7, "keys": 1.0, "pad": 0.9, "lead": 1.0, "brass": 0.5},
}
MIX_TRANSITIONS = {"podium": 2.0}


def final_lap_stinger(ctx):
    x = leads.riser(ctx.rng("st_riser"), ctx.grid.bar_s, tone_hz=330)
    hit = ctx.play(chords(["A5"], 1, 4, vel=1.0), leads.brass(players=6), "st_brass")[:, :ctx.smp(3)]
    out = np.zeros((2, x.shape[1] + hit.shape[1]))
    out[:, :x.shape[1]] += x
    out[:, x.shape[1]:] += hit + 0.6 * leads.impact(ctx.rng("st_imp"))[:, :hit.shape[1]]
    return fx.reverb(out, 0.6, wet=0.2)


def victory_stinger(ctx):
    fan = line("C5/0.5 E5/0.5 G5/0.5 C6/2.5", vel=0.9)
    x = ctx.gm(fan, program="trumpet") + 0.5 * ctx.play(fan.transpose(12), synths.bell(), "st_bell")
    return fx.reverb(x[:, :ctx.smp(8)], 0.7, wet=0.25)


STINGERS = {"final_lap": final_lap_stinger, "victory": victory_stinger}
