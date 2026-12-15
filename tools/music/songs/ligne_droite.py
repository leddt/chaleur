"""« Ligne droite » — synthwave / outrun night drive, the main (menu) theme.

F# minor, 117.6 BPM (a bar is exactly 90000 samples), 32 bars = 4 sections of 8:
  S1 bars 1-8   F#m D A E x2          intro feel: pads, pulse bass, sparse lead echo
  S2 bars 9-16  F#m D A E x2          the hook (saw lead), full groove
  S3 bars 17-24 Bm D A E Bm D E E     bridge: half-time drums, gallop bass, counter-melody
  S4 bars 25-32 D E F#m F#m D E C#sus4 C#   climax: lead an octave up, 16th hats, claps
Fills every 4 bars (snare 16ths) and 8 bars (tom rolls); crash on each section start.

Stems: drums_light (hats/shaker/rim), drums_full (kick, gated-reverb snare, toms,
crash), bass (octave-pulse saw + sub, kick sidechain), harmony (supersaw + strings
pads, FM e-piano, soft root drone, mallet counter-line in S1/S3), lead (saw hook + delay), drive (16th pluck
arpeggio), fx (risers, reverse cymbals, impacts).

    python3 tools/music/render.py ligne_droite --png
"""
import os
import sys

import numpy as np

if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from seq import Curve, Note, Part, arp, chords, line, steps  # noqa: E402
import drums  # noqa: E402
import fx  # noqa: E402
import leads  # noqa: E402
import synths  # noqa: E402
from theory import note  # noqa: E402

META = {
    "id": "ligne_droite", "title_fr": "Ligne droite", "theme": "synthwave / outrun night drive",
    "bpm": 117.6, "key": "F# minor", "bars": 32, "beats_per_bar": 4, "seed": 1984,
    "default_context": "menu", "transition_s": 1.0,
}
THEME_FR = "Une autoroute de nuit sous les néons, pied au plancher jusqu'à l'horizon."
LOOP = 128.0
SEC = 32.0   # beats per section
PROG = (["F#m", "D", "A", "E"] * 4
        + ["Bm", "D", "A", "E", "Bm", "D", "E", "E"]
        + ["D", "E", "F#m", "F#m", "D", "E", "C#sus4", "C#"])
ROOTS = [r.rstrip("msu4") for r in PROG]          # "F#", "D", "C#"...


def _sec(beat):
    return int(beat // SEC) % 4


def _low_root(name):
    """Root MIDI note in E1..D#2 (28..39): the pulse bass register."""
    n = note(name + "1")
    return n + 12 if n < 28 else n


# ---------------------------------------------------------------- kick / sidechain

def _kick_part():
    p = Part()
    for bar in range(32):
        s = _sec(4 * bar)
        if s == 2:   # half-time bridge
            pat = "x.........x....." if bar % 4 != 3 else "x.........x.x..."
        elif bar % 8 == 7:
            pat = "x...x...x...x.x."
        else:
            pat = "x...x...x...x..."
        p += steps(pat, 36, start=4 * bar)
    return p


KICK = _kick_part()


def _duck(ctx, depth):
    return fx.duck(ctx.n, ctx.grid, [n.start for n in KICK], depth, release_beats=0.5, loop_beats=LOOP)


# ---------------------------------------------------------------- drums

def drums_light(ctx):
    """Soft top: 8th hats with ghosts, shaker in S2/S4, rim on 4, ride bell in the bridge."""
    part = Part()
    for bar in range(32):
        s, b0 = _sec(4 * bar), 4 * bar
        rows = {"chh": "x.o.x.o.x.o.x.o." if s != 2 else "x...o...x...o..."}
        if s in (1, 3):
            rows["shaker"] = "..o...o...o...o."
        if s == 2:
            rows["ride_bell"] = "o.......o......."
        if bar % 2 == 1:
            rows["rim"] = "............o..."
        part += drums.pattern(rows, start=b0, loop_beats=LOOP)
    part = part.humanize(ctx.rng("light"), ctx.grid, ms=4, vel=0.06)
    k = drums.kit(levels={"chh": 0.5, "shaker": 0.5, "rim": 0.22, "ride_bell": 0.3},
                  chh={"decay": 0.035, "tune": -2})
    x = ctx.play(part, k, "light")
    x = ctx.fx(x, lambda y: fx.compress(y, -30, 4, 0.5, 60, 0, mix=0.6))
    return ctx.fx(x, lambda y: fx.reverb(fx.eq(y, hp_hz=300, high_hz=6000, high_db=-6, peaks=[(7500, -2.0, 0.9)], lp_hz=11000), 0.5, wet=0.12))


def _gate(ctx, beats, open_s=0.26, close_ms=25):
    """Gated-reverb envelope (n,): open open_s after each hit, then a fast close."""
    g = np.zeros(ctx.n)
    o, c = int(open_s * 44100), int(close_ms * 44.1)
    shape = np.concatenate([np.ones(o), np.linspace(1, 0, c) ** 2])
    for b in beats:
        s = ctx.smp(b % LOOP)
        for off in (s, s - ctx.n):
            i0, i1 = max(off, 0), min(off + len(shape), ctx.n)
            if i1 > i0:
                g[i0:i1] = np.maximum(g[i0:i1], shape[i0 - off:i1 - off])
    return g


def drums_full(ctx):
    """Kick, big 80s gated snare (synth + GM power kit), open hats, tom fills, crashes."""
    snare, rest = Part(), Part()
    for bar in range(32):
        s, b0 = _sec(4 * bar), 4 * bar
        if s == 2:
            sn = "........x......." if bar % 4 != 3 else "........x...xoxx"
        elif bar % 8 == 7:
            sn = "....x.......x..."
        elif bar % 4 == 3:
            sn = "....x.......xoxo"
        else:
            sn = "....x.......x..."
        snare += steps(sn, 38, start=b0)
        rows = {"ohh": "..x...x...x...x." if s != 2 else "......x.......x."}
        rows["chh"] = "xoxoxoxoxoxoxoxo" if s != 2 else "x.o.x.o.x.o.x.o."
        if s == 3:
            rows["clap"] = "....x.......x..."
        if bar % 8 == 0:
            rows["crash"] = "x"
        if bar % 8 == 7:   # tom roll into the next section
            rows["tom_hi"] = "........xx.o...."
            rows["tom_mid"] = "...........x.x.."
            rows["tom_lo"] = "...............x" if s != 3 else "..............xx"
            rows["ohh"] = "..x...x........."
        rest += drums.pattern(rows, start=b0, loop_beats=LOOP)
    rng = ctx.rng("full")
    snare = snare.humanize(rng, ctx.grid, ms=2, vel=0.04)
    k = drums.kit(levels={"kick": 1.0, "snare": 0.9, "ohh": 0.45, "chh": 0.4, "clap": 0.5, "crash": 0.6,
                          "tom_hi": 0.8, "tom_mid": 0.8, "tom_lo": 0.85},
                  kick={"decay": 0.38, "drive": 2.2, "f0": 150, "f1": 46, "click": 0.8},
                  snare={"decay": 0.2, "tone": 0.5, "snap": 0.9},
                  ohh={"cut": 0.12})
    kick = ctx.play(KICK.humanize(rng, ctx.grid, ms=1, vel=0.03), k, "kick")
    sn = ctx.play(snare, k, "snare") + 0.45 * ctx.gm(snare.vel(0.9), drums=True, kit="power")
    hits = [n.start for n in snare if n.vel > 0.7]
    gate = _gate(ctx, hits)
    sn = ctx.fx(sn, lambda y: y + 0.9 * fx.reverb(y, 0.92, 0.35, wet=1.0, dry=0.0, hp_hz=250) * np.tile(gate, 3))
    other = ctx.play(rest.humanize(rng, ctx.grid, ms=3, vel=0.05), k, "rest")
    other = ctx.fx(other, lambda y: fx.reverb(y, 0.7, wet=0.15))
    x = kick + sn + other
    return ctx.fx(x, lambda y: fx.saturate(fx.compress(y, -14, 3, 10, 120, 2, mix=0.5), 2, 0.3))


# ---------------------------------------------------------------- bass

def bass(ctx):
    """Octave-pulse saw bass (8ths; gallop in the bridge) + sub, pumped by the kick."""
    part, sub = Part(), Part()
    for bar, ch in enumerate(ROOTS):
        s, b0, r = _sec(4 * bar), 4 * bar, _low_root(ch)
        nxt = _low_root(ROOTS[(bar + 1) % 32])
        if s == 2:
            pat, pit = "x.xxx.xxx.xxx.xx", [r, r + 12, r + 12] * 4
        elif bar % 8 == 7:
            pat, pit = "x.x.x.x.x.x.xxxx", [r, r + 12] * 3 + [r, r + 2, r + 3, nxt - 1 if nxt > r else r + 5]
        else:
            pat, pit = "x.x.x.x.x.x.x.x.", [r, r + 12] * 4
        part += steps(pat, pit, start=b0).gate(0.55)
        sub += steps("x.x.x.x.x.x.x.x." if s != 2 else "x.......x.......", r, start=b0).gate(0.8)
    part = part.humanize(ctx.rng("bass"), ctx.grid, ms=2, vel=0.05).accent(1.0, 0.12)
    cut = Curve([(0, 260), (30, 420), (32, 420), (62, 520), (64, 380), (94, 700), (96, 700),
                 (126, 900), (128, 260)], "exp")
    saw = synths.analog_bass("saw", cutoff=260, env_amt=800, decay=0.09, res=1.1, sub=0.0,
                             drive=2.0, keytrack=0.3, gain=0.7)
    x = ctx.play(part, saw, "pulse", auto={"cutoff": cut})
    x = x + 0.8 * ctx.play(sub, synths.sub_bass(harm=0.08, drive=1.3), "sub")
    x = x * _duck(ctx, -9.0)
    return ctx.fx(x, lambda y: fx.mono_below(fx.saturate(fx.compress(y, -20, 4, 2, 90, 4), 4, 0.6), 160))


# ---------------------------------------------------------------- harmony

def harmony(ctx):
    """Lush pads (supersaw + strings), soft FM e-piano comping and a root drone."""
    cut = Curve([(0, 1200), (32, 1700), (60, 1700), (64, 1000), (92, 2400), (96, 2600),
                 (120, 3000), (128, 1200)], "exp")
    pad = ctx.play(chords(PROG, 4, 3, vel=0.6, center=62), synths.supersaw_pad(voices=7, detune=18, a=0.35, r=1.2),
                   "saw", auto={"cutoff": cut})
    strings = ctx.play(chords(PROG, 4, 4, vel=0.45, center=74), synths.strings_pad(cutoff=3200, gain=0.35), "str")
    ep = Part()
    for bar, ch in enumerate(PROG):
        s = _sec(4 * bar)
        rh = ["x.....x.....x...", "x.....x.....x...", "x.......x.......", "x.....x...x...x."][s]
        ep += chords([ch], 4, 4, rhythm=rh, vel=0.5, center=66, start=4 * bar)
    ep = ep.humanize(ctx.rng("ep"), ctx.grid, ms=5, vel=0.06)
    epx = ctx.play(ep, synths.epiano(bark=0.25, decay=1.2), "ep")
    drone = Part([Note(4 * b, 4, _low_root(r) + 12, 0.6) for b, r in enumerate(ROOTS)])
    dr = ctx.play(drone, synths.analog_bass("saw", cutoff=240, env_amt=0, a=0.15, r=0.4, res=0.7,
                                            sub=0.0, drive=1.2, gain=0.5), "drone", legato=True)
    ir = fx.make_ir(ctx.rng("hall"), 3.2)
    wide = (pad + 0.7 * strings) * _duck(ctx, -3.0)
    glass = ctx.play(_glass_part().humanize(ctx.rng("glass"), ctx.grid, ms=4, vel=0.04),
                     synths.bell(ratio=1.0, index=1.2, decay=2.4), "glass")
    x = wide + 0.55 * fx.chorus(epx, ctx.seconds, 0.5) + 0.12 * dr + 0.3 * fx.width(glass, 1.4)
    return ctx.fx(x, lambda y: fx.conv_reverb(y, ir, 0.3))


# Soft mallet counter-line (chord tones, long notes) in S1 and S3: the top line of the
# calm mix (the lead is out there) that stays under the hook when the lead plays.
GLASS = {0: "C#5/4 D5/2 F#5/2 E5/4 B4/2 G#4/2 A4/2 C#5/2 F#5/4 E5/2 C#5/2 B4/4",
         64: "D5/4 F#5/4 E5/2 C#5/2 B4/4 F#5/2 D5/2 A4/4 G#4/2 B4/2 E5/4"}


def _glass_part():
    out = Part()
    for beat, txt in GLASS.items():
        out += line(txt, start=beat, vel=0.55)
    return out.gate(0.9)


# ---------------------------------------------------------------- lead

HOOK = ("C#5/1.5 B4/0.5 A4/1 C#5/1 D5/3 E5/0.5 D5/0.5 C#5/1.5 A4/0.5 E4/1 A4/1 B4/3 r/1 "
        "C#5/1.5 B4/0.5 A4/1 C#5/1 F#5/2 E5/1 D5/1 E5/1.5 C#5/0.5 A4/1 C#5/1 B4/2 G#4/1 B4/1")
BRIDGE = ("D5/2 C#5/1 B4/1 F#4/4 E4/1 A4/1 C#5/2 B4/4 "
          "D5/2 E5/1 F#5/1 A5/2 F#5/2 G#5/3 E5/1 B4/2 r/2")
CLIMAX = ("A5/1.5 F#5/0.5 D5/1 F#5/1 G#5/1.5 E5/0.5 B4/1 E5/1 A5/3 G#5/0.5 F#5/0.5 C#6/2 B5/1 A5/1 "
          "A5/1.5 F#5/0.5 D5/1 F#5/1 B5/1.5 G#5/0.5 E5/1 G#5/1 F#5/4 F5/2 G#5/1 C#5/1")
ECHO = "F#5/6 r/2 r/8 C#5/1 E5/1 F#5/2 r/4 r/8"    # S1: the climax resolves, then a short call


def lead(ctx):
    """Soaring saw lead: hook (S2), counter-melody (S3), octave-up climax (S4)."""
    tune = (line(ECHO, start=0) + line(HOOK, start=SEC) + line(BRIDGE, start=2 * SEC)
            + line(CLIMAX, start=3 * SEC))
    tune = tune.humanize(ctx.rng("lead"), ctx.grid, ms=3, vel=0.04)
    voice = leads.synth_lead("saw", detune=9, cutoff=3400, res=1.0, vib_cents=14, vib_rate=5.5,
                             vib_delay=0.25, glide=0.05, drive=1.4)
    x = ctx.play(tune, voice, "lead", legato=True)
    low = ctx.play(tune.transpose(-12).vel(0.6), leads.synth_lead("square", detune=5, cutoff=1800),
                   "lead_low", legato=True)
    bell = ctx.play(line(CLIMAX, start=3 * SEC).transpose(12).vel(0.5), synths.bell(decay=1.2), "bell")
    y = x + 0.35 * low + 0.18 * bell
    return ctx.fx(y, lambda z: fx.reverb(fx.delay(z, ctx.grid, 0.75, 0.38, 0.3, tone_hz=3500),
                                         0.8, wet=0.22, predelay_ms=20))


# ---------------------------------------------------------------- drive

def drive(ctx):
    """16th pluck arpeggio (8ths in the bridge), filter opening over each section."""
    pats = ["0121", "0123", "02", "01230121"]
    part = Part()
    for bar, ch in enumerate(PROG):
        s = _sec(4 * bar)
        unit = 0.5 if s == 2 else 0.25
        cut = [1800, 2600, 2200, 3600][s] + 120 * (bar % 8)
        part += arp([ch], pats[s], unit, 4, octave=4, octaves=2, gate=0.7,
                    vel=0.65, start=4 * bar).with_p(cutoff=cut)
    part = part.accent(1.0, 0.2).humanize(ctx.rng("arp"), ctx.grid, ms=1.5, vel=0.04)
    x = ctx.play(part, leads.pluck("saw", cutoff=2400, decay=0.18, res=1.4), "arp")
    x = fx.width(x * _duck(ctx, -5.0), 1.3)
    return ctx.fx(x, lambda y: fx.reverb(fx.delay(y, ctx.grid, 0.75, 0.4, 0.35, tone_hz=4000), 0.6, wet=0.15))


# ---------------------------------------------------------------- fx

def _reverse_crash(ctx, key, beats=4):
    y = np.asarray(drums.cymbal(ctx.rng(key), 1.0, decay=1.6))
    y = y[..., :ctx.smp(beats)][..., ::-1]
    return y * np.linspace(0, 1, y.shape[-1]) ** 1.5


def fx_stem(ctx):
    """Section transitions: risers, reverse crashes, impacts and a downlifter."""
    x = ctx.silence()
    bar = ctx.grid.bar_s
    x = ctx.place(leads.riser(ctx.rng("r1"), 2 * bar, tone_hz=185), LOOP, end=True, out=x)
    x = ctx.place(leads.riser(ctx.rng("r2"), 2 * bar, f0=200, f1=4000, tone_hz=247), 2 * SEC, end=True, out=x)
    for b in (SEC, 3 * SEC):
        x = ctx.place(_reverse_crash(ctx, "rc%d" % b), b, end=True, out=x)
    x = ctx.place(leads.impact(ctx.rng("i0")), 0, out=x)
    x = ctx.place(0.8 * leads.impact(ctx.rng("i3"), f0=95), 3 * SEC, out=x)
    x = ctx.place(leads.downlifter(ctx.rng("dn"), 2 * bar), 2 * SEC, out=x)
    return ctx.fx(x, lambda y: fx.reverb(y, 0.85, wet=0.3))


STEMS = {"drums_light": drums_light, "drums_full": drums_full, "bass": bass, "harmony": harmony,
         "lead": lead, "drive": drive, "fx": fx_stem}

_S = list(STEMS)


def _mix(*levels):
    return dict(zip(_S, levels))


# Relative levels inside each context (song_tres.py scales each context to its target).
#                  light full  bass  harm  lead  drive fx
MIXES = {
    "menu":       _mix(0.45, 0.45, 0.50, 0.60, 0.50, 0.40, 0.30),
    "lobby":      _mix(0.35, 0.00, 0.35, 0.70, 0.00, 0.35, 0.00),
    "garage":     _mix(0.40, 0.30, 0.40, 0.60, 0.00, 0.45, 0.00),
    "race_calm":  _mix(0.20, 0.00, 0.18, 0.55, 0.00, 0.00, 0.00),
    "final_lap_calm": _mix(0.30, 0.10, 0.28, 0.55, 0.00, 0.20, 0.00),
    "race_tense": _mix(0.50, 0.70, 0.60, 0.35, 0.55, 0.55, 0.35),
    "final_lap":  _mix(0.55, 0.75, 0.62, 0.40, 0.62, 0.60, 0.45),
    "podium":     _mix(0.40, 0.40, 0.50, 0.70, 0.60, 0.30, 0.30),
}
MIX_TRANSITIONS = {"podium": 2.0}


# ---------------------------------------------------------------- stingers

def final_lap_stinger(ctx):
    """Bar 1: snare build + rising arpeggio; bar 2: F#m hit (saws, kick, gated snare)."""
    b = ctx.grid.bar_s
    build = drums.pattern({"snare": "x...x...x.x.xxxx", "kick": "x...x...x...x..."}).vel(0.8)
    k = drums.kit(snare={"decay": 0.18})
    dr = ctx.play(build + drums.pattern({"kick": "x", "crash": "x"}, start=4), k, "st_dr")
    run = line("F#4/0.25 A4/0.25 C#5/0.25 F#5/0.25 " * 2 + "A4/0.25 C#5/0.25 F#5/0.25 A5/0.25 " * 2)
    arpx = ctx.play(run, leads.pluck("saw", cutoff=3000), "st_arp")
    hit = ctx.play(chords(["F#m"], 6, 3, vel=1.0, center=62, start=4), synths.supersaw_pad(a=0.01, r=0.8),
                   "st_pad") + ctx.play(chords(["F#5"], 6, 2, start=4), leads.brass(players=6), "st_br")
    m = ctx.smp(12)
    x = (dr + 0.6 * arpx + hit)[:, :m]
    x[:, :ctx.smp(4)] += leads.riser(ctx.rng("st_r"), b, tone_hz=370)[..., :ctx.smp(4)]
    x = ctx.place(0.7 * leads.impact(ctx.rng("st_i")), 4, out=x)
    x[:, -ctx.smp(1):] *= np.linspace(1, 0, ctx.smp(1))
    return _tail(ctx, fx.reverb(_pad_bar(ctx, x), 0.85, wet=0.25))


def victory_stinger(ctx):
    """D - E - F# major (picardy) fanfare: saw lead over pads, with a crash on the F#."""
    fan = line("A4/0.5 B4/0.5 C#5/0.5 D5/0.5 E5/1 G#5/1 A#5/3 ~/3", vel=0.9)
    lead_x = ctx.play(fan.legato(0.02), leads.synth_lead("saw", detune=9, vib_cents=16), "v_lead", legato=True)
    pads = ctx.play(chords(["D", "E"], 2, 3, vel=0.8, center=62) + chords(["F#"], 8, 3, vel=0.9, center=64, start=4),
                    synths.supersaw_pad(a=0.05, r=1.5), "v_pad")
    k = drums.kit(snare={"decay": 0.2})
    dr = ctx.play(drums.pattern({"kick": "x.......x...x...x...", "snare": "....x...x.x.x...",
                                 "crash": "................x"}), k, "v_dr")
    bassx = ctx.play(line("D2/2 E2/2 F#1/7", vel=0.9), synths.analog_bass(cutoff=500, sub=0.0), "v_bass")
    x = 0.8 * lead_x + pads + 0.8 * dr + 0.7 * bassx
    x = x[:, :ctx.smp(12)]
    x[:, -ctx.smp(2):] *= np.linspace(1, 0, ctx.smp(2)) ** 2
    return _tail(ctx, fx.reverb(fx.delay(_pad_bar(ctx, x), ctx.grid, 0.75, 0.3, 0.2), 0.85, wet=0.25))


def _pad_bar(ctx, x):
    """One silent bar after a stinger so its reverb / echo tail is not cut off."""
    return np.concatenate([x, np.zeros((2, ctx.smp(4)))], axis=1)


def _tail(ctx, x, fade_s=0.3):
    """Fades the last fade_s seconds (the end of the reverb tail) to silence."""
    m = int(fade_s * 44100)
    x[:, -m:] *= np.linspace(1, 0, m) ** 2
    return x


STINGERS = {"final_lap": final_lap_stinger, "victory": victory_stinger}
