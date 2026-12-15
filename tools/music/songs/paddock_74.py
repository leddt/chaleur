"""Paddock 74: 1970s funk-rock rally soundtrack (vintage racing film), E dorian, 105 BPM.

32 bars = 4 sections of 8 bars (A vamp / B call-and-response / C half-time bridge / D
vamp reprise), each ending on a turnaround with a drum fill.

    python3 tools/music/render.py paddock_74 --png

Stems: drums_light (GM hats, congas, synth shaker/tamb), drums_full (GM room kit: kick,
snare with ghost notes, toms, crashes + synth sub kick), bass (GM finger bass, dead
notes and octave pops, sine sub), harmony (synth organ with Leslie + GM Rhodes comp + vibraphone counter-line),
drive (synth clavinet with auto-wah + GM muted-guitar scratch), brass (GM section +
synth brass shine: stabs, answers, bridge swells), lead (GM overdrive guitar through an
envelope wah). race_calm = harmony + light percussion + soft bass; race_tense adds the
kit, clav, brass and wah lead.
"""
import numpy as np

import drums
import fx
import leads
import synths
from recur import svf
from seq import Curve, Note, Part, chords, line, steps
from theory import chord

META = {
    "id": "paddock_74", "title_fr": "Paddock 74",
    "theme": "funk-rock de film de rallye des années 70",
    "bpm": 105, "key": "E dorian", "bars": 32, "beats_per_bar": 4, "seed": 74,
    "default_context": "menu", "transition_s": 1.0,
}
LOOP = 128.0
SEC = 32.0      # beats per section
# One chord per bar. A/D = i9-IV9 dorian vamp, B adds a descending turn, C = bridge.
PROG = (["Em9", "A9", "Em9", "A9", "Em9", "A9", "Cmaj7", "B7"]
        + ["Em9", "A9", "Em9", "A9", "Cmaj7", "Bm7", "Am7", "B7"]
        + ["Cmaj7", "Cmaj7", "Bm7", "Bm7", "Am7", "Am7", "B7", "B7"]
        + ["Em9", "A9", "Em9", "A9", "Em9", "A9", "G6", "B7"])
SECTION = "ABCD"


def _sec(bar):
    return SECTION[bar // 8]


def _root(sym, lo=28):
    """Chord root as a bass note in [lo, lo + 12)."""
    r = chord(sym, 1)[0]
    while r < lo:
        r += 12
    while r >= lo + 12:
        r -= 12
    return r


def _bars(fn):
    """Concatenates fn(bar, sym) -> Part (bar-relative) over the 32 bars."""
    out = Part()
    for b, sym in enumerate(PROG):
        out += fn(b, sym).shift(4 * b)
    return out


# ---------------------------------------------------------------- drums

def _full_bar(b, _sym):
    s, k = _sec(b), b % 8
    if k == 7:                                   # turnaround fill (bigger before D)
        big = s == "C"
        rows = {"kick": "X.....x........x", "snare": ("....X.xx" if big else "....X..g") + "xxgx....",
                "tom_hi": "............xx..", "tom_mid": "..............x.", "tom_lo": "...............x"}
    elif s == "C":                               # half-time bridge
        rows = {"kick": "X.......x.x.....", "snare": "..g...g.X...g..g"}
    elif s == "B":
        rows = {"kick": "X..x..x...X..x..", "snare": "....X..g.gg.X.g."}
    else:
        rows = {"kick": "X.....x...X..x.." if k % 2 == 0 else "X.....x.x.X.....",
                "snare": "....X..g.g..X..g" if k != 3 else "....X..g.g..X.xx"}
    if k != 7:
        rows["chh"] = "xgxgXgxgxgxgXgxg" if s != "C" else "x.g.x.g.x.g.x.gg"
        if k % 2 == 1 and s != "C":
            rows["chh"], rows["ohh"] = "xgxgXgxgxgxgXg.g", "..............o."
    else:
        rows["chh"] = "x.g.x.g."
    if k == 0 and s != "C":
        rows["crash"] = "x"
    return drums.pattern(rows)


def drums_full(ctx):
    part = _bars(_full_bar).swing(0.12).humanize(ctx.rng("full"), ctx.grid, ms=3, vel=0.05)
    x = ctx.gm(part, drums=True, kit="room")
    kicks = part.where(lambda n: n.pitch == 36)
    sub = ctx.play(kicks.vel(0.8), drums.kit(kick={"decay": 0.16, "f0": 110, "f1": 52, "click": 0.0}), "subkick")
    x = fx.eq(x + 0.2 * fx.lp(sub, 160), 70, -4, 8000, 1.5, peaks=[(350, -2.5, 1.0)], hp_hz=38)
    glue = lambda y: fx.saturate(fx.compress(y, -20, 4, 3, 80, 5, mix=0.75), 4, 0.4)   # noqa: E731
    return ctx.fx(x, lambda y: fx.reverb(glue(y), 0.25, 0.6, wet=0.1))


def _light_bar(b, _sym):
    s, k = _sec(b), b % 8
    rows = {"chh": "..o...o...o...o." if s != "C" else "..g.......g.....",
            "shaker": "o.g.o.g.o.g.o.g." if s != "C" else "g.o.g.o.g.o.g.o."}
    if k == 7:
        rows["rim"] = "........o..o.o.."
    if s in "BD":
        rows["tamb"] = "....o.......o..."
    p = drums.pattern(rows)
    # congas (GM 62 mute hi, 63 open hi, 64 low): A/D tumbao, C sparser
    cong = "..g.o..g..o.og.." if s != "C" else "......o.......o."
    p += steps(cong, [62, 63, 64, 63, 62], vel=0.55)
    return p


def drums_light(ctx):
    part = _bars(_light_bar).swing(0.12).humanize(ctx.rng("light"), ctx.grid, ms=4, vel=0.07)
    gm_keys = (37, 42, 62, 63, 64)
    x = ctx.gm(part.where(lambda n: int(n.pitch) in gm_keys), drums=True, kit="room")
    syn = ctx.play(part.where(lambda n: int(n.pitch) not in gm_keys),
                   drums.kit(levels={"shaker": 0.6, "tamb": 0.45}), "light")
    x = x + syn
    tone = lambda y: fx.eq(y, 200, -3, 5000, -6, peaks=[(7500, -2.5, 0.9)], lp_hz=9000)   # noqa: E731  (no 8 kHz bump)
    return ctx.fx(x, lambda y: fx.reverb(fx.compress(tone(y), -24, 3, 2, 80, 4), 0.3, 0.6, wet=0.12))


# ---------------------------------------------------------------- bass

_BASS = {   # (rhythm, interval per hit); g = dead note
    "a": ("X.gx..x.X..x.xg.", [0, 0, 12, 10, 0, 12, 7, 0]),
    "b": ("X..x.xg.X.x..x.x", [0, 12, 10, 0, 0, 7, 10, 12]),
    "c": ("X.....x.x..x....", [0, 0, 7, 12]),
    "fill": ("X.x.x.xxx.x.xxxx", [0, 7, 10, 12, 10, 7, 12, 10, 7, 4, 0]),
}


def _bass_bar(b, sym):
    s, k = _sec(b), b % 8
    key = "fill" if k == 7 else "c" if s == "C" else ("b" if (s == "B" or k % 2) else "a")
    rhythm, iv = _BASS[key]
    r = _root(sym)
    p = steps(rhythm, [r + i for i in iv])
    for n in p:
        n.dur = 0.12 if n.vel < 0.3 else (0.9 if key == "c" and n.start in (0.0,) else 0.22)
    return p


def bass(ctx):
    part = _bars(_bass_bar).swing(0.12).humanize(ctx.rng("bass"), ctx.grid, ms=3, vel=0.05)
    x = ctx.gm(part, program="finger_bass")
    sub = ctx.play(part.where(lambda n: n.vel > 0.5 and n.pitch < 40), synths.sub_bass(harm=0.05), "sub")
    x = x + 0.35 * sub
    return ctx.fx(x, lambda y: fx.mono_below(fx.compress(fx.saturate(y, 3, 0.25), -20, 4, 4, 80, 3), 120))


# ---------------------------------------------------------------- harmony

_RHODES = {"A": "x.....x...x.....", "B": "..x...x.....x...", "C": "x.......x.....x.", "D": "x..x....x.x....."}


def harmony(ctx):
    org = ctx.play(chords(PROG, 4, 3, vel=0.55, center=58), synths.organ("068740000", click=0.15, r=0.08), "organ")
    org = ctx.fx(org, lambda y: fx.rotary(y, ctx.seconds, 0.9, depth=0.5))
    swell = Curve([(0, 70), (60, 80), (64, 85), (92, 115), (96, 80), (128, 70)], "smooth")
    comp = Part()
    for b, sym in enumerate(PROG):
        comp += chords([sym], 4, 4, rhythm=_RHODES[_sec(b)], vel=0.55, center=65, start=4 * b)
    comp = Part(Note(n.start, max(n.dur, 0.75), n.pitch, n.vel, n.p) for n in comp)
    rh = ctx.gm(comp.humanize(ctx.rng("rh"), ctx.grid, ms=6, vel=0.08), program="epiano", cc={11: swell})
    rh = fx.autopan(rh, 105 / 60 / 8, 0.35, ctx.seconds)
    vib = ctx.gm(_vibes_part().transpose(12).humanize(ctx.rng("vib"), ctx.grid, ms=5, vel=0.05),
                 program="vibraphone", volume=100)
    # Organ a step back and its 250 Hz build-up cut; Rhodes + vibes fill 1-2 kHz (the
    # calm mix lives on this stem: it must not be a low drone under bright hats).
    tone = lambda y: fx.eq(y, 180, -3, peaks=[(250, -4.0, 0.9), (1200, 3.0, 0.7), (2500, 2.0, 0.8)], hp_hz=110)   # noqa: E731
    x = 0.45 * org + 1.25 * rh + 0.8 * vib
    return ctx.fx(x, lambda y: fx.reverb(fx.chorus(tone(y), ctx.seconds, 0.35), 0.5, 0.5, wet=0.2))


# Vibraphone counter-line (chord tones, long notes, played an octave up: 1-2 kHz) for sections A, B and D: the calm
# mix's top line. The C bridge rests (the brass swells there), so the loop breathes.
VIBES = {
    0: "B4/2 D5/2 C#5/3 B4/1 F#5/4 E5/2 C#5/2 G5/2 F#5/2 E5/4 E5/2 G5/2 F#5/2 D#5/2",
    8: "E5/1 r/1 G5/2 A5/2 G5/1 E5/1 F#5/4 r/2 C#5/1 E5/1 G5/3 E5/1 F#5/2 D5/2 E5/2 C5/2 D#5/4",
    24: "B4/2 D5/2 E5/2 C#5/2 F#5/2 G5/2 A5/4 G5/2 F#5/2 E5/2 C#5/2 D5/2 E5/2 F#5/2 D#5/2",
}


def _vibes_part():
    out = Part()
    for bar, txt in VIBES.items():
        out += line(txt, start=4 * bar, vel=0.6)
    return out.gate(0.92)


# ---------------------------------------------------------------- drive

def pan(x, p):
    """Constant-power balance of a stereo signal (-1 left .. 1 right)."""
    a = (p + 1) * np.pi / 4
    return np.stack([x[0] * np.cos(a) * 1.414, x[1] * np.sin(a) * 1.414])

_CLAV = {"A": "x.gx.x.gx.gx.x.g", "B": "x.xg.xgx.gx.x.xg", "C": "x...x.g.x...x.g.", "D": "xgx.gx.gx.gxx.xg"}


def _clav_bar(b, sym):
    s = _sec(b)
    tones = sorted(chord(sym, 4))
    third, seventh = tones[1], tones[3] if len(tones) > 3 else tones[2]
    hits = steps(_CLAV[s], 0)
    out = Part()
    for i, h in enumerate(hits):
        if h.vel > 0.5:
            pitches = [third + 12 if third < 64 else third, seventh + 12 if seventh < 67 else seventh]
        else:
            pitches = [tones[0] + 12]
        for p in pitches:
            out.append(Note(h.start, 0.18, p, h.vel, {}))
    return out


def drive(ctx):
    part = _bars(_clav_bar).swing(0.12).humanize(ctx.rng("clav"), ctx.grid, ms=3, vel=0.05)
    wah = Curve([(0, 0.2), (2, 0.8), (4, 0.3), (6, 0.85), (8, 0.2)], "smooth")
    wah = Curve([(t + 8 * i, v) for i in range(16) for t, v in wah.points], "smooth")
    clav = ctx.play(part, synths.clav(wah=0.65, decay=0.35), "clav", pan=-0.3, auto={"wah": wah})
    scratch = Part()
    for b, sym in enumerate(PROG):
        tones = sorted(chord(sym, 4))[-3:]
        if _sec(b) != "C":
            scratch += steps("....x.g.....x.gx", tones, vel=0.7, start=4 * b).gate(0.5)
    gtr = ctx.gm(scratch.swing(0.12), program="muted_guitar")
    x = clav + 0.7 * pan(gtr, 0.4)
    glue = lambda y: fx.saturate(fx.compress(y, -24, 4, 1, 60, 6), 3, 0.5)   # noqa: E731
    return ctx.fx(x, lambda y: fx.reverb(glue(y), 0.3, 0.6, wet=0.12))


# ---------------------------------------------------------------- brass

def _brass_part(ctx):
    k = ctx.key
    out = Part()
    # A: turnaround stabs (bars 7-8)
    out += chords(["Cmaj7", "B7"], 4, 4, rhythm="x..x..x.....x...", vel=0.9, center=67, start=24)
    # B: answers on even bars to the guitar's calls
    ans = line("r/2 3'/0.25 4'/0.25 5'/0.5! 7'/0.5 8'/0.5", k, vel=0.85)
    for bar in (1, 3):
        out += ans.shift(SEC + 4 * bar)
    out += chords(["Cmaj7", "Bm7", "Am7", "B7"], 4, 4, rhythm="x.....x...x.....", vel=0.85, center=67, start=SEC + 16)
    # C: swells (one held chord per 2 bars)
    out += chords(["Cmaj7", "Bm7", "Am7", "B7"], 8, 4, vel=0.55, center=64, start=2 * SEC).gate(0.95)
    # D: stab vamp + full turnaround
    for bar in range(6):
        out += chords([PROG[24 + bar]], 4, 4, rhythm="x......x..x....." if bar % 2 == 0 else "......x.x.......",
                      vel=0.8, center=67, start=3 * SEC + 4 * bar)
    out += chords(["G6", "B7"], 4, 4, rhythm="x..x..x...x.x.x.", vel=0.95, center=67, start=3 * SEC + 24)
    return out


def brass(ctx):
    part = _brass_part(ctx)
    stabs = Part(Note(n.start, n.dur if n.dur > 1 else min(n.dur, 0.3), n.pitch, n.vel, n.p) for n in part)
    swell = Curve([(0, 110), (64, 110), (64.01, 50), (70, 120), (72, 50), (78, 120), (80, 50), (86, 120),
                   (88, 50), (94, 127), (96, 110), (128, 110)], "lin")
    x = ctx.gm(stabs, program="brass_section", cc={11: swell})
    shine = ctx.play(stabs.where(lambda n: n.dur <= 1).transpose(12).vel(0.7), leads.brass(players=3, gain=0.2), "shine")
    x = x + 0.35 * shine
    return ctx.fx(x, lambda y: fx.reverb(fx.compress(y, -16, 2.5, 10, 120, 2), 0.45, 0.5, wet=0.18))


# ---------------------------------------------------------------- lead

H1 = "r/0.5 5/0.25 7/0.25 8/0.75 7/0.25 5/0.5 7/0.5 5/0.5 3/0.5 4/0.25 3/0.25 1/1.5 r/2"
H2 = "r/0.5 8/0.5 10/0.75 8/0.25 7/0.5 8/0.5 5/1 6/0.5 5/0.25 3/0.25 5/1 r/2"
H3 = "8/0.5 7/0.5 5/0.5 3/0.5 5/1.5 r/0.5 #7,/0.5 2/0.5 4/0.5 5/0.5 4/0.5 2/0.5 r/1"
H3b = "8/0.5 7/0.5 5/0.5 3/0.5 5/1 3/0.5 5/0.5 7/0.5 8/0.5 9/0.5 10/0.5 #7/2"
CALL = "r/0.5 1'/0.25 7/0.25 5/0.5 7/0.5 8/1! r/1.25 3'/0.25 r/4"
BRIDGE = "7/3 5/1 3/4 4/3 2/1 5/4 3/3 1/1 8/4 #7,/2 2/2 4/2 5/2"


def _lead_part(ctx):
    k = ctx.key
    L = lambda s, t: line(s, k, octave=1, vel=0.8).shift(t)    # noqa: E731
    out = L(H1, 0) + L(H2, 8) + L(H1, 16) + L(H3, 24)
    out += L(CALL, SEC) + L(CALL, SEC + 8) + line("r/1 5/0.5 7/0.5 8/2", k, octave=1).shift(SEC + 16)
    out += L(BRIDGE, 2 * SEC).vel(0.85)
    out += L(H1, 3 * SEC) + L(H2, 3 * SEC + 8) + L(H1, 3 * SEC + 16) + L(H3b, 3 * SEC + 24)
    return Part(Note(n.start, n.dur * (0.92 if n.dur < 1 else 1.0), int(round(n.pitch)), n.vel, n.p) for n in out)


def _wah_env(ctx, part):
    """Envelope wah control (n,): each note kicks the band-pass up, it settles back."""
    env = np.zeros(ctx.n)
    t = np.arange(ctx.smp(2.0)) / 44100.0
    shape = (1 - np.exp(-t / 0.03)) * np.exp(-t / 0.35)
    for n in part:
        s = ctx.smp(n.start) % ctx.n
        seg = shape[:min(len(shape), ctx.smp(n.dur) + 2000)] * n.vel
        idx = (s + np.arange(len(seg))) % ctx.n
        env[idx] = np.maximum(env[idx], seg)
    return 450.0 * 2 ** (2.6 * env)


def lead(ctx):
    part = _lead_part(ctx).humanize(ctx.rng("lead"), ctx.grid, ms=5, vel=0.05)
    g = ctx.gm(part, program="overdrive_guitar", volume=110)
    cut = np.tile(_wah_env(ctx, part), 3)
    wahf = lambda y: np.stack([0.35 * c + 1.6 * svf(c, cut, 2.8, "bp") for c in y])   # noqa: E731
    x = ctx.fx(g, wahf)
    x = fx.eq(x, 120, -4, 7000, -4, hp_hz=150)
    return ctx.fx(x, lambda y: fx.reverb(fx.delay(y, ctx.grid, 0.75, 0.25, 0.15, pingpong=True), 0.5, 0.5, wet=0.15))


STEMS = {"drums_light": drums_light, "drums_full": drums_full, "bass": bass, "harmony": harmony,
         "drive": drive, "brass": brass, "lead": lead}

# Relative levels inside each context; tools/music/song_tres.py scales every context to
# its loudness target (game/audio/README.md "Loudness"), so only the balance matters here.
# race_calm: organ/Rhodes/vibes bed, soft bass, quiet hats (no 8 kHz ticking over a hollow
# mid). final_lap_calm: the calm bed plus a hint of clav and kit, no lead or brass.
MIXES = {
    "menu":       {"drums_light": 0.45, "drums_full": 0.35, "bass": 0.5, "harmony": 0.55, "drive": 0.35, "brass": 0.25, "lead": 0.3},
    "lobby":      {"drums_light": 0.3, "drums_full": 0.0, "bass": 0.4, "harmony": 0.6, "drive": 0.25, "brass": 0.0, "lead": 0.0},
    "garage":     {"drums_light": 0.4, "drums_full": 0.25, "bass": 0.45, "harmony": 0.5, "drive": 0.45, "brass": 0.0, "lead": 0.0},
    "race_calm":  {"drums_light": 0.12, "drums_full": 0.0, "bass": 0.25, "harmony": 0.5, "drive": 0.0, "brass": 0.0, "lead": 0.0},
    "final_lap_calm": {"drums_light": 0.25, "drums_full": 0.1, "bass": 0.35, "harmony": 0.5, "drive": 0.2, "brass": 0.0, "lead": 0.0},
    "race_tense": {"drums_light": 0.45, "drums_full": 0.64, "bass": 0.62, "harmony": 0.3, "drive": 0.55, "brass": 0.45, "lead": 0.55},
    "final_lap":  {"drums_light": 0.5, "drums_full": 0.62, "bass": 0.62, "harmony": 0.3, "drive": 0.6, "brass": 0.6, "lead": 0.6},
    "podium":     {"drums_light": 0.4, "drums_full": 0.4, "bass": 0.5, "harmony": 0.55, "drive": 0.25, "brass": 0.55, "lead": 0.4},
}
MIX_TRANSITIONS = {"podium": 2.0, "race_tense": 0.6}


# ---------------------------------------------------------------- stingers

def final_lap_stinger(ctx):
    """Bar 1: snare roll crescendo + rising brass; bar 2 downbeat: Em9 hit with crash."""
    roll = steps("xxxxxxxxxxxxxxxx", 38, vel=1.0)
    for i, n in enumerate(roll):
        n.vel = 0.3 + 0.7 * i / 15
    hit = drums.pattern({"kick": "X", "crash": "X"}, start=4)
    dr = ctx.gm(roll + hit + drums.pattern({"tom_hi": "............x.x.", "tom_lo": ".............x.x"}),
                drums=True, kit="room")
    rise = line("1/0.5 3/0.5 4/0.5 5/0.5 7/0.5 8/0.5 9/0.5 10/0.5", ctx.key, octave=1, vel=0.9)
    big = chords(["Em9"], 3, 4, vel=1.0, center=67, start=4)
    br = ctx.gm(rise + big, program="brass_section") + 0.6 * ctx.gm(Part([Note(4, 3, 28, 1.0)]), program="finger_bass")
    x = (dr + br)[:, :ctx.smp(8)]
    return fx.reverb(x, 0.55, 0.5, wet=0.2)


def victory_stinger(ctx):
    """Brass fanfare climbing to a bright E major 9 (picardy), Rhodes + drums."""
    fan = line("5/0.5 7/0.5 8/0.5 9/0.5 10/1 8/0.5 10/0.5 12/4", ctx.key, octave=0, vel=0.95)
    fan = Part(Note(n.start, n.dur, int(n.pitch), n.vel, n.p) for n in fan)
    chord_end = chords(["Emaj9"], 4, 4, vel=0.9, center=68, start=4)
    pre = chords(["Cmaj7", "D"], 2, 4, rhythm="x.....x.", vel=0.85, center=67)
    br = ctx.gm(fan + chord_end + pre, program="brass_section")
    rh = ctx.gm(chords(["Emaj9"], 4, 4, vel=0.7, center=64, start=4), program="epiano")
    ba = ctx.gm(steps("X.....x.X.......", [36, 38, 28]) + Part([Note(4, 4, 28, 1.0)]), program="finger_bass")
    dr = ctx.gm(drums.pattern({"kick": "X.....x.X...X...X", "snare": "....X.......X.xxX",
                               "crash": "................X"}), drums=True, kit="room")
    x = (br + 0.6 * rh + 0.8 * ba + dr)[:, :ctx.smp(10)]
    return fx.reverb(x, 0.65, 0.5, wet=0.22)


STINGERS = {"final_lap": final_lap_stinger, "victory": victory_stinger}
