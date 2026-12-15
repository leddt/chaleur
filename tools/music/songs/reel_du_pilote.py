"""« Reel du pilote »: Québécois trad reel meets an electronic racing beat.

Original reel in D (mixolydian colour: C naturals over the C chord, C# over A), AABB
form over 32 bars at 126 BPM (one loop = one full tune, ~61 s):
    A1 (bars 1-8)   A2 (9-16)   B1 (17-24)   B2 (25-32, turnaround back to A).
Stems:
    drums_light  podorythmie (heel/toe foot stomps) + soft shaker, stomp fills
    drums_full   electronic kick, clap/snare, hats, spoons, crashes, fills every 8 bars
    bass         plucked upright-ish bass + sub, root/fifth bounce with walk-ups
    harmony      harmonium (GM reed organ) + soft tonewheel organ, swelling chords
    drive        steel-guitar boom-chuck, accordion off-beat vamp, synth pluck arp, risers
    lead         two fiddles (synth bowed + GM fiddle) playing the reel with cuts/triplets
    air          gentle flute melody in long notes (the calm-mix tune, call/response)
race_calm = drums_light + harmony + bass + air (soft); race_tense = everything driving.

    python3 tools/music/render.py reel_du_pilote --png
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from seq import Curve, Note, Part, line, steps  # noqa: E402
from theory import chord  # noqa: E402
import drums  # noqa: E402
import fx  # noqa: E402
import leads  # noqa: E402
import synths  # noqa: E402

META = {
    "id": "reel_du_pilote", "title_fr": "Reel du pilote",
    "theme": "reel québécois trad + beat électro de course",
    "theme_fr": "Un reel de violoneux qui tape du pied sur un beat de course électro.",
    "bpm": 126, "key": "D major", "bars": 32, "beats_per_bar": 4, "seed": 1124,
    "default_context": "menu", "transition_s": 1.0,
}
LOOP = 128.0
BARS = 32
SECTION_STARTS = (0, 8, 16, 24)          # A1 A2 B1 B2 (bar indexes)
FILL_BARS = (7, 15, 23, 31)

# One entry per bar; "G A" = two chords of two beats.
_A = ["D", "D", "C", "D", "D", "D", "G A", "D"]
_A2 = ["D", "D", "C", "D", "D", "G", "A", "D"]
_B1 = ["G", "G", "D", "D", "C", "C", "D A", "A"]
_B2 = ["G", "G", "D", "D", "C", "G", "A", "A7"]
PROG = _A + _A2 + _B1 + _B2


def harmony_spans():
    """[(start_beat, beats, symbol)] for the whole loop."""
    out = []
    for b, s in enumerate(PROG):
        parts = s.split()
        d = 4 / len(parts)
        out += [(4 * b + i * d, d, sym) for i, sym in enumerate(parts)]
    return out


# ------------------------------------------------------------------ the tune (eighths)
TUNE_A = [
    "A4 D5 D5 F#5 E5 D5 F#5 A5",
    "B5 A5 F#5 A5 D6 A5 F#5 D5",
    "E5 C5 C5 G4 C5 E5 G5 E5",
    "F#5 D5 E5 C5 D5 A4 F#4 A4",
    "D5 F#5 A5 F#5 G5 E5 F#5 D5",
    "E5 F#5 G5 A5 B5 A5 G5 F#5",
]
TUNE_A1_END = ["G5 B5 A5 G5 E5 A5 C#5 E5", "D5/1 A4 F#4 D4/1 E4 F#4"]
TUNE_A2_END = ["G5 E5 D5/1/6 E5/1/6 D5/1/6 B4 G5 B5 A5 G5",   # bar 14 over G (triplet roll)
               "A5 E5 C#5 E5 A5 C#6 B5 A5",
               "D6/1 A5 F#5 D5 A4 B4 C#5"]
TUNE_B1 = [
    "B5 G5 G5 B5 D6 B5 G5 B5",
    "A5 G5 F#5 G5 E5 D5 B4 D5",
    "A5 F#5 F#5 A5 D6 A5 F#5 A5",
    "G5 F#5 E5 F#5 D5 A4 B4 C5",
    "E5 G5 C6 G5 E5 C5 G4 C5",
    "E5 D5 C5 E5 G5 E5 D5 C5",
    "D5 F#5 A5 F#5 E5 C#5 A4 C#5",
    "E5 A5 G5 E5 C#5 E5 A5 G5",
]
TUNE_B2_END = ["E5 G5 C6 B5 A5 G5 E5 C5",
               "D5 G5 B5 G5 D6 B5 A5/1/6 B5/1/6 A5/1/6 G5",
               "A5 E5 C#5 E5 A5 C#6 B5 A5",
               "G5 E5 C#5 E5 G5 F#5 E5 C#5"]


def tune_bars():
    a1 = TUNE_A + TUNE_A1_END
    a2 = TUNE_A[:5] + TUNE_A2_END
    b2 = TUNE_B1[:4] + TUNE_B2_END
    bars = a1 + a2 + TUNE_B1 + b2
    assert len(bars) == BARS
    return bars


def tune(vel=0.8) -> Part:
    """The reel with fiddle bowing: on-beat notes re-bowed (gated), off-beat notes
    slurred into the next one; repeated notes get a 'cut' (grace from a third above),
    bar-starting long jumps a slide from below; off-beat pulse accents (the reel lilt)."""
    out = Part()
    for b, txt in enumerate(tune_bars()):
        bar = line(txt, unit=0.5, start=4 * b, vel=vel)
        assert abs(sum(n.dur for n in bar) - 4) < 1e-6, (b, txt)
        out += bar
    out = out.sorted()
    res = Part()
    for i, n in enumerate(out):
        p = dict(n.p)
        pos = (n.start % 1.0)
        short = n.dur < 0.3
        if i and out[i - 1].pitch == n.pitch and not short:
            p["grace"] = 4 if n.pitch < 86 else 2           # cut
        elif n.start % 4 == 0 and i and abs(out[i - 1].pitch - n.pitch) >= 5:
            p["grace"] = -2                                   # slide in
        v = n.vel * (1.08 if abs(pos - 0.5) < 1e-6 else 0.95)
        if n.start % 2 == 0:
            v *= 1.05
        slur = abs(pos - 0.5) < 1e-6 or short               # off-beats tie into the next note
        dur = n.dur if slur else n.dur * 0.86
        if abs(pos - 0.5) < 1e-6:
            p["bow"] = -0.4
        res.append(Note(n.start, dur, n.pitch, float(min(v, 1.0)), p))
    return res


# ------------------------------------------------------------------ shared rhythm
KICK_BEATS = [float(b) for b in range(int(LOOP))
              if b not in (57, 59, 63) and not 116 <= b < 124]   # half-time bar 15, break, breakdown


def _duck(ctx, depth=-5.0):
    return fx.duck(ctx.n, ctx.grid, KICK_BEATS, depth, release_beats=0.4, loop_beats=LOOP)


def drums_light(ctx):
    """Podorythmie, the calm layer: heel on each beat, a toe pickup before beats 1/3 in
    the B part, soft shaker in the repeats, stomp fills at phrase ends."""
    part = Part()
    for b in range(BARS):
        sec = b // 8
        if b in FILL_BARS:
            row = "X...x...X.x.X.x." if b != 31 else "X...x...X.xxX.X."
        elif sec >= 2:
            row = "X...x.....o.x..." if b % 2 else "X...x...x...x.o."
        else:
            row = "X...x...x...x..."
        part += drums.pattern({"stomp": row}, start=4 * b)
        if sec in (1, 3):
            part += drums.pattern({"shaker": "..g...g...g...g."}, start=4 * b, vel=0.8)
    part = part.swing(0.12).humanize(ctx.rng("light"), ctx.grid, ms=5, vel=0.06)
    kit = drums.kit(levels={"stomp": 1.0, "shaker": 0.3, "rim": 0.4}, stomp={"flam": 0.018, "room": 0.6})
    x = ctx.play(part, kit, "light")
    ir = fx.make_ir(ctx.rng("floor"), 0.9, damp_hz=4000)
    return ctx.fx(x, lambda y: fx.compress(fx.conv_reverb(y, ir, 0.18), -20, 2.5, 10, 120, 2))


def drums_full(ctx):
    """Electronic kick four-on-the-floor, clap+snare backbeat, hats/spoons growing per
    section, crash on each section start, tom/snare fills every 8 bars. The second half
    of each 8-bar section changes its top (busier hats, ride, spoon triplets), bar 14 is
    a half-time bar before A2's end and bars 29-30 a kick-less breakdown, so the 32-bar
    groove never repeats the same 4 bars twice."""
    part = Part()
    hats = ["x.x.x.x.x.x.x.x.", "..x...x...x...x.", "xxoxxxoxxxoxxxox", "x.xxx.xxx.xxx.xo"]
    hats2 = ["x.xxx.x.x.xxx.x.", "x.x.x.x.x.x.x.x.", "x.o.x.o.x.o.x.oo", "xxoxxxoxxxoxxxox"]
    for b in range(BARS):
        sec, k = divmod(b, 8)
        late = 4 <= k < 7                                   # second half of the section
        rows = {"kick": "x...x...x...x..." if b != 15 else "x...x...x.......",
                "clap": "....x.......x...", "snare": "....x.......x..."}
        if sec in (0, 2):
            rows["chh"] = hats2[sec] if late else hats[sec]
        else:
            rows["chh"] = hats2[sec] if late else "x.x.x.x.x.x.x.x."
            rows["ohh"] = "..x...x...x...x." if not late else "......x.......x."
        if late and sec in (1, 3):
            rows["ride"] = "x.x.x.x.x.x.x.x."
        rows["stomp"] = "..o...o...o...o." if b not in FILL_BARS else ""
        if sec >= 1:
            rows["spoons"] = "x.gxx.gxx.gxx.gx" if sec % 2 else "x..xx..xx..xx.g."
            if late:
                rows["spoons"] = "xgxxgxxgxxgxxgxg" if sec % 2 else "x.gx..gxx.gx..gx"
        if b == 14:                                         # half-time bar
            rows.update(kick="x.......x.......", clap="........x.......", snare="........x.....o.")
        if b in (29, 30):                                   # breakdown: no kick, light claps
            rows.update(kick="", snare="", clap="....o.......o...", stomp="x...x...x...x...")
        if b in FILL_BARS:
            rows.pop("clap")
            rows.pop("ride", None)
            rows["snare"] = ["....x.......x.x.", "....x...x.xxxxxx", "....x...x..x..x.",
                             "....x...xxxxXXXX"][sec]
            rows["tom_hi"] = "........x.x....." if sec != 1 else ""
            rows["tom_mid"] = "............x.x." if sec in (0, 2) else ""
            rows["tom_lo"] = "..............xx" if sec == 2 else ""
        part += drums.pattern(rows, start=4 * b, loop_beats=LOOP)
        if b in SECTION_STARTS:
            part += drums.pattern({"crash": "X"}, start=4 * b)
        if b % 2 == 1 and b not in FILL_BARS and sec >= 2 and b not in (29,):
            part += drums.pattern({"tamb": "....x.......x..."}, start=4 * b, vel=0.6)
    part = part.swing(0.1).humanize(ctx.rng("full"), ctx.grid, ms=3, vel=0.05)
    kit = drums.kit(levels={"kick": 1.0, "clap": 0.55, "snare": 0.55, "chh": 0.35, "ohh": 0.3,
                            "spoons": 0.4, "crash": 0.45, "tamb": 0.3, "tom_hi": 0.7, "tom_mid": 0.7,
                            "tom_lo": 0.7, "stomp": 0.55, "ride": 0.22},
                    kick={"decay": 0.3, "drive": 2.2, "f1": 46}, snare={"tone": 0.5})
    x = ctx.play(part, kit, "full")
    return ctx.fx(x, lambda y: fx.saturate(fx.compress(y, -16, 3.5, 6, 90, 3, mix=0.6), 2.5, 0.3))


def bass(ctx):
    """Root on 1, fifth on the and-of-2, root/fifth on 3, approach note on the and-of-4."""
    part = Part()
    spans = harmony_spans()
    for i, (t, d, sym) in enumerate(spans):
        root = chord(sym, 2)[0]
        if root > 45:
            root -= 12
        fifth = root + 7
        nxt = chord(spans[(i + 1) % len(spans)][2], 2)[0]
        nxt = nxt - 12 if nxt > 45 else nxt
        if d == 4:
            notes = [(0, 1.4, root, 0.9), (1.5, 0.45, fifth, 0.55), (2, 1.4, root + 12 if t % 8 else root, 0.75),
                     (3.5, 0.45, nxt - 1 if nxt - 1 != root else nxt + 2, 0.5)]
        else:
            notes = [(0, 1.4, root, 0.85), (1.5, 0.45, fifth, 0.5)]
        part += Part([Note(t + a, du, p, v) for a, du, p, v in notes])
    part = part.humanize(ctx.rng("bass"), ctx.grid, ms=4, vel=0.05)
    plk = ctx.play(part, synths.pluck_bass(decay=1.1, bright=0.3, body=0.7), "pluck")
    sub = ctx.play(part.gate(0.9), synths.sub_bass(harm=0.08), "sub")
    x = plk + 0.45 * sub
    return ctx.fx(x, lambda y: fx.mono_below(fx.compress(y, -16, 3.5, 8, 100, 2), 140))


def harmony(ctx):
    """Harmonium: GM reed organ chords breathing with 2-bar expression swells, a soft
    tonewheel organ underneath, roomy reverb."""
    syms = [s for _, _, s in harmony_spans()]
    starts = [(t, d) for t, d, _ in harmony_spans()]
    from theory import voice_lead
    voiced = voice_lead([chord(s, 4) for s in syms], 62)
    part = Part()
    for (t, d), ch in zip(starts, voiced):
        for p in ch:
            part.append(Note(t, d * 0.98, int(p), 0.7))
    pts = []
    for b in range(0, BARS, 2):
        pts += [(4 * b, 70), (4 * b + 4, 100), (4 * b + 7.5, 78)]
    pts.append((LOOP, 70))
    org = ctx.gm(part, program="reed_organ", cc={11: Curve(pts, "smooth")}, volume=110)
    tone = ctx.play(part.transpose(-12).vel(0.6), synths.organ("006800000", click=0.05), "organ")
    x = org + 0.35 * tone
    ir = fx.make_ir(ctx.rng("hall"), 2.2)
    return ctx.fx(x, lambda y: fx.conv_reverb(fx.chorus(y, ctx.seconds, 0.3, 2.0, mix=0.25), ir, 0.25))


def _strum(t, notes, vel, up=False, spread=0.022, dur=0.4):
    ns = sorted(notes, reverse=up)
    return Part([Note(t + i * spread, dur, int(p), vel * (0.8 if up else 1.0)) for i, p in enumerate(ns)])


def drive(ctx):
    """Guitar boom-chuck, accordion off-beat vamp, synth pluck arp (A2/B2), risers."""
    gtr, acc, arp_p = Part(), Part(), Part()
    for t, d, sym in harmony_spans():
        ch = chord(sym, 3)
        ch = [p + 12 if p < 52 else p for p in ch] + [chord(sym, 4)[0]]
        b = int(t // 4)
        for k in range(int(d * 2)):
            tt = t + 0.5 * k
            if k % 2 == 0:
                gtr += _strum(tt, ch, 0.75 if (tt % 2 == 0) else 0.6)
            else:
                gtr += _strum(tt, ch, 0.55, up=True, dur=0.3)
                acc += Part([Note(tt, 0.32, int(p), 0.62) for p in chord(sym, 4)])
        if (b // 8) in (1, 3) or b >= 28:
            seq = [ch[0] + 12, ch[1] + 12, ch[2] + 12, ch[1] + 24]
            for k in range(int(d * 4)):
                arp_p.append(Note(t + 0.25 * k, 0.2, int(seq[k % 4]), 0.5 + 0.2 * (k % 4 == 0)))
    gtr = gtr.humanize(ctx.rng("gtr"), ctx.grid, ms=3, vel=0.05)
    g = ctx.gm(gtr, program="steel_guitar", volume=100)
    a = ctx.gm(acc, program="accordion", volume=95)
    plk = ctx.play(arp_p, leads.pluck(cutoff=3500, decay=0.18, ks=0.3), "arp",
                   auto={"cutoff": Curve([(0, 1800), (32, 4500), (64, 1800), (96, 5500), (128, 1800)], "exp")})
    plk = ctx.fx(plk, lambda y: fx.delay(y, ctx.grid, 0.75, 0.3, 0.25))
    x = 0.9 * fx.width(g, 1.3) + 0.5 * fx.haas(a, 8) + 0.32 * fx.width(plk, 1.5)
    for beat in (64.0, LOOP):                      # risers into B and back into A
        x = ctx.place(0.5 * leads.riser(ctx.rng("riser", beat), ctx.grid.bar_s, tone_hz=294), beat, end=True, out=x)
    x = x * _duck(ctx, -4)
    return ctx.fx(x, lambda y: fx.reverb(fx.compress(y, -18, 2.5, 10, 120, 2), 0.45, wet=0.12))


def lead(ctx):
    """Two fiddlers: synthesized bowed fiddle (left) + GM fiddle (right) from A2 on;
    an accordion doubles the tune an octave down in B2."""
    t = tune()
    t = t.humanize(ctx.rng("fid"), ctx.grid, ms=4, vel=0.04)
    f1 = ctx.play(t, leads.fiddle(vib_cents=14, vib_delay=0.12, bow_noise=0.18, brightness=7000),
                  "fiddle", legato=True, pan=-0.22)
    t2 = Part([Note(n.start, n.dur * 0.95, int(n.pitch), n.vel * 0.85) for n in t if n.start >= 32])
    f2 = ctx.gm(t2, program="fiddle", volume=100, cc={1: [(0, 20)]})
    f2 = fx.width(np.stack([0.75 * f2[0], f2[1]]), 0.8)
    t3 = Part([Note(n.start, n.dur, int(n.pitch) - 12, n.vel * 0.7) for n in t if n.start >= 96])
    acc = ctx.gm(t3, program="accordion", volume=80)
    x = f1 + 0.55 * f2 + 0.3 * acc
    ir = fx.make_ir(ctx.rng("lead_hall"), 1.8)
    return ctx.fx(x, lambda y: fx.conv_reverb(fx.eq(y, 250, -1.5, 6000, 1.0, peaks=[(3000, -2.0, 1.5)], hp_hz=180), ir, 0.2))


AIR = [  # (bar, text) in beats; bars 9-12 rest (the harmonium answers alone)
    (0, "F#5/3 E5/1 D5/2 A4/2 G4/3 C5/1 D5/3 r/1 F#5/2 A5/2 B5/2 A5/1 F#5/1 G5/2 E5/1 C#5/1 D5/3 r/1"),
    (12, "F#5/2 A5/2 B5/3 r/1 A5/2 E5/2 D5/3 r/1"),
    (16, "B4/2 D5/2 G5/3 r/1 A5/2 F#5/2 D5/3 r/1 E5/2 G5/2 C6/2 G5/2 F#5/2 E5/2 C#5/3 r/1"),
    (24, "D5/2 B4/2 G4/3 r/1 F#4/2 A4/2 D5/3 r/1 E5/2 G5/2 B5/2 G5/2 A5/2 E5/2 G5/2 E5/1 C#5/1"),
]


def air(ctx):
    """Gentle flute melody in long notes outlining the tune (the calm-mix melody)."""
    part = Part()
    for bar, txt in AIR:
        part += line(txt, start=4 * bar, vel=0.62)
    part = part.gate(0.95).humanize(ctx.rng("air"), ctx.grid, ms=6, vel=0.04)
    fl = ctx.gm(part, program="flute", volume=100, cc={11: [(0, 95)], 1: [(0, 10)]})
    bell = ctx.play(part.where(lambda n: n.dur >= 3).vel(0.35), synths.bell(), "bell")
    ir = fx.make_ir(ctx.rng("air_hall"), 2.6)
    x = fl + 0.25 * bell
    return ctx.fx(x, lambda y: fx.conv_reverb(y, ir, 0.32))


STEMS = {"drums_light": drums_light, "drums_full": drums_full, "bass": bass, "harmony": harmony,
         "drive": drive, "lead": lead, "air": air}

_S = list(STEMS)


def _mix(**kw):
    return {s: float(kw.get(s, 0.0)) for s in _S}


# Relative levels inside each context (song_tres.py scales each context to its target).
MIXES = {
    "menu":       _mix(drums_light=0.5, drums_full=0.3, bass=0.5, harmony=0.5, drive=0.45, lead=0.55),
    "lobby":      _mix(drums_light=0.4, bass=0.45, harmony=0.6, drive=0.35, air=0.55),
    "garage":     _mix(drums_light=0.45, bass=0.5, harmony=0.45, drive=0.5, air=0.4),
    "race_calm":  _mix(drums_light=0.28, bass=0.31, harmony=0.40, air=0.33),
    "final_lap_calm": _mix(drums_light=0.38, drums_full=0.1, bass=0.4, harmony=0.4, air=0.33),
    "race_tense": _mix(drums_light=0.45, drums_full=0.66, bass=0.62, harmony=0.32, drive=0.52, lead=0.82),
    "final_lap":  _mix(drums_light=0.5, drums_full=0.7, bass=0.64, harmony=0.36, drive=0.6, lead=0.88),
    "podium":     _mix(drums_light=0.5, drums_full=0.3, bass=0.5, harmony=0.6, drive=0.45, lead=0.6),
}
MIX_TRANSITIONS = {"podium": 2.0}


# ------------------------------------------------------------------ stingers
def _stack(*xs):
    m = max(x.shape[1] for x in xs)
    out = np.zeros((2, m))
    for x in xs:
        out[:, :x.shape[1]] += x
    return out


def final_lap_stinger(ctx):
    """One bar: stomp roll + fiddle run up the D scale, then a D hit (fiddles, accordion,
    brass, kick, crash) on the next downbeat ringing for two beats."""
    run = line("D5 E5 F#5 G5 A5 B5 C#6 D6 E6 F#6 A6 B6 A6 F#6 E6 C#6", unit=0.25, vel=0.85)
    hit = Part([Note(4, 1.8, p, 1.0, {"grace": -2}) for p in (74, 86)])
    fid = ctx.play(Part(list(run) + list(hit)), leads.fiddle(vib_cents=16), "st_fid")
    chord_hit = Part([Note(4, 1.6, p, 1.0) for p in (50, 57, 62, 66, 69)])
    acc = ctx.gm(chord_hit, program="accordion")
    br = ctx.gm(chord_hit.transpose(12), program="brass_section")
    kit = drums.kit(levels={"stomp": 1.0, "crash": 0.6}, kick={"drive": 2.2, "decay": 0.3})
    dr = ctx.play(drums.pattern({"stomp": "x.x.x.x.xxxxXXXX", "kick": "", "snare": "........o.x.xxXX"})
                  + drums.pattern({"kick": "X", "crash": "X", "stomp": "X"}, start=4), kit, "st_dr")
    x = _stack(fid, 0.5 * acc, 0.5 * br, dr)[:, :ctx.smp(8)]
    x = x + 0.4 * ctx.place(leads.riser(ctx.rng("st_r"), ctx.grid.bar_s, tone_hz=294), 4, end=True)[:, :x.shape[1]]
    fade = np.ones(x.shape[1])
    f0 = ctx.smp(6.5)
    fade[f0:] = np.linspace(1, 0, x.shape[1] - f0) ** 2
    return fx.reverb(x * fade, 0.55, wet=0.18)


def victory_stinger(ctx):
    """Two-bar cadence: fiddle phrase over D-G-A-D with stomps, ending on a held D chord."""
    phrase = line("A5/0.5 B5/0.5 A5/0.5 F#5/0.5 G5/0.5 B5/0.5 D6/0.5 B5/0.5 "
                  "A5/0.5 F#5/0.5 E5/0.5 C#5/0.5 D5/1 A5/1 D6/4", vel=0.9)
    phrase[-1].p["grace"] = -2
    fid = ctx.play(phrase, leads.fiddle(vib_cents=20), "v_fid")
    fid2 = ctx.gm(phrase.transpose(-12).vel(0.8), program="fiddle")
    spans = [(0, 1, "D"), (1, 1, "G"), (2, 1, "D"), (3, 1, "A"), (4, 0.5, "D"), (4.5, 0.5, "A"), (5, 3, "D")]
    acc = Part()
    for t, d, s in spans:
        for p in chord(s, 4):
            acc.append(Note(2 * t, 2 * d * 0.95, p, 0.8))
    a = ctx.gm(acc, program="accordion")
    br = ctx.gm(Part([Note(10, 4, p, 1.0) for p in (62, 66, 69, 74)]), program="brass_section")
    kit = drums.kit(kick={"drive": 2.0})
    dr = ctx.play(drums.pattern({"stomp": "X.o.x.o.X.o.x.o.X.o.x.o.XxXxX..."})
                  + drums.pattern({"kick": "X", "crash": "X"}, start=10), kit, "v_dr")
    x = _stack(fid, 0.4 * fid2, 0.5 * a, 0.45 * br, dr)[:, :ctx.smp(16)]
    fade = np.ones(x.shape[1])
    f0 = ctx.smp(13)
    fade[f0:] = np.linspace(1, 0, x.shape[1] - f0) ** 2
    return fx.reverb(x * fade, 0.65, wet=0.22)


STINGERS = {"final_lap": final_lap_stinger, "victory": victory_stinger}
