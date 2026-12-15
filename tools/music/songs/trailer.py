"""« Chaleur » trailer cue: a LINEAR 48-bar arrangement (80.000 s), not a game loop.

    python3 tools/music/linear.py trailer --png

144 BPM (a beat = 25 frames at 60 fps, a bar = 100 frames), E minor, the energy of
« Grille de départ » (big-beat riff, breakbeat, siren lead, power-chord stabs) with the
main theme of « Ligne droite » (its hook, octave-pulse bass and 16th pluck arpeggio,
transposed to E minor) under the features montage and on the end card.
Follows tools/trailer/storyboard.md (sync points in CUES -> tools/trailer/cue_sheet.json):
  1-2 intro (engines idling + low pad)   3-4 pulse (muffled kick, hats; gear clack 3.1)
  5-6 build (riser, engine rev, accelerating snare roll; hard stop on 6.4.5)
  7 DROP (title)  9 tagline stab  11-22 section A (17 hit)  23-32 breakdown B (main theme)
  33-34 re-entry  35-36 build (tom fill 36.4)  37-40 climax C  41-42 podium fanfare
  43-46 end card (theme on the tonic)  47 button  48 ring-out, silence from 79.8 s.
Stems: drums, bass, harmony, stabs, lead (the bed) and hits (impacts, whooshes, reverse
cymbals, engine revs / pass-bys, clack: exported alone as trailer_hits.wav).
"""
import numpy as np

from seq import Curve, Note, Part, arp, chords, line, steps
import drums
import fx
import leads
import oneshots as sfx
import synths

META = {"id": "trailer", "title_fr": "Chaleur — bande-annonce", "theme": "big-beat électro-rock, bande-annonce",
        "bpm": 144, "key": "E minor", "bars": 48, "beats_per_bar": 4, "seed": 2026,
        "linear": True, "tail_bars": 3}
OUT_DIR = "build/trailer/music"
CUE_SHEET = "tools/trailer/cue_sheet.json"
TARGET_LUFS = -14.0
CEILING_DBTP = -1.3          # margin for the 44.1 -> 48 kHz resample and the AAC encode
LEVELS = {"drums": 0.0, "bass": -1.0, "harmony": -5.0, "stabs": -5.5, "lead": -4.0, "hits": -3.0}
HITS = ("hits",)
GAPS = [(23.5, 24.0)]        # 6.4 "and": half a beat of nothing before the drop
FADE_OUT = (188.0, 79.8)     # from 48.1, digital silence for the last 0.2 s
# Loudness arc (dB on the whole mix, linear between points): quiet cold open, title and A
# a notch under the climax, breakdown left to its thinner arrangement, climax on top.
# The build ends 3.5 dB under the drop (the drop must land bigger than the riser).
ARC = [(0, -6.5), (8, -5.0), (16, -4.5), (23.5, -3.5), (24, 0.0), (40, -1.5), (88, -1.0), (128, -0.5),
       (136, -0.5), (144, 1.0), (160, 1.0), (168, 0.0), (184, 0.0)]


def B(bar: int, beat: float = 1) -> float:
    """bar.beat (1-based, as in the storyboard) -> beats from the start."""
    return 4 * (bar - 1) + (beat - 1)


CHORDS = ("Em Em Em Em C D  Em Em C D  Em G C D Em G Am B  C D B B  "
          "Em Em Em C G D Em C G D  Em G C D  Em G C D  C B  Em C G D Em Em").split()
ROOT = {"E": 40, "G": 43, "A": 45, "B": 35, "C": 36, "D": 38}
POWER = {"E": 52, "G": 55, "A": 57, "B": 47, "C": 48, "D": 50}


def root(bar: int) -> int:
    return ROOT[CHORDS[bar - 1][0]]


def sect(bar: int) -> str:
    for last, name in ((2, "intro"), (4, "pulse"), (6, "build1"), (10, "title"), (22, "A"), (32, "B"),
                       (34, "re"), (36, "build2"), (40, "C"), (42, "pod"), (46, "end")):
        if bar <= last:
            return name
    return "button"


def env(ctx, pts, kind="lin"):
    """Per-sample gain from [(beat, gain)]."""
    return ctx.curve(Curve(pts, kind))


# ------------------------------------------------------------------ drums

GA = {"kick": "X.x.......X..x..", "snare": "....X..g.g..X..g"}
GB = {"kick": "X.........XX....", "snare": "....X..g...gX.g."}
GD = ({"kick": "X.x...x...X..x.x", "snare": "....X..g.g..X..g"},
      {"kick": "X..x......XX..x.", "snare": "....X..g...gX.g."})
FILL = {"kick": "X.x.....X.......", "snare": "....X...gxgxXxXX", "tom_hi": "........x.x.....",
        "tom_lo": "..........x.x..."}
HATS16 = "xgoxxgoxxgoxxgox"


def _rows(bar: int) -> dict:
    s, odd = sect(bar), bar % 2 == 0
    if s in ("intro", "button") or bar == 48:
        return {}
    if s in ("pulse", "build1"):
        return {"chh": "x.o.x.o.x.o.x.o." if s == "pulse" else "xoxoxoxoxoxoxoxo"}
    if s in ("title", "A"):
        r = dict(GB if odd else GA)
        r.update(chh=HATS16, clap="....X.......X...", ohh="..............x." if odd else "")
        if bar in (10, 16, 22):
            r.update(FILL)
        elif bar in (14, 18, 20):
            r["snare"] = r["snare"][:12] + "XgxX"
        if bar >= 19:
            r["tamb"] = "....x.......x..."
        return r
    if s == "B":
        if bar <= 24:
            return {"kick": "X...............", "chh": "x...o...x...o...", "shaker": "..g...g...g...g."}
        r = {"kick": "X.........x.....", "rim": "........X.......", "chh": "x.o.x.o.x.o.x.o.",
             "shaker": "..o...o...o...o."}
        if bar == 32:
            r = {"chh": "x.o.x.o.x.o.x.o.", "snare": "..........o.o.xx", "shaker": "..o...o...o...o."}
        return r
    if s == "re":
        if bar == 33:
            return {"kick": "X...X...X...X...", "chh": "x.o.x.o.x.o.x.o."}
        return {"kick": "X...X...X...X...", "snare": "....X.......X...", "chh": HATS16}
    if s == "build2":
        if bar == 35:
            return {"kick": "X...X...X...X...", "chh": HATS16}
        return {"kick": "X.X.X.X.X.X.X...", "chh": HATS16[:12], "tom_hi": "............XX..",
                "tom_mid": "..............X.", "tom_lo": "...............X"}
    if s == "C":
        r = dict(GD[bar % 2])
        r.update(chh=HATS16, clap="....X.......X...", tamb="..x...x...x...x.", ohh="......x.......x.")
        if bar == 40:
            r.update(kick="X.x...x.X.......", snare="....X...XxXxXXXX", tom_hi="........x.x.....",
                     tom_lo="..........x.x...")
        return r
    if s == "pod":
        if bar == 41:
            return {"kick": "X.....X.X.......", "snare": "X.....X.X.......", "chh": "........xoxoxoxo"}
        return {"kick": "X.x.X.x.X.x.X.x.", "snare": "....X.......XXXX", "chh": HATS16, "tamb": "....x.......x..."}
    if s == "end":
        r = {"kick": "X.........x.....", "snare": "........X.......", "chh": "x.o.x.o.x.o.x.o.",
             "shaker": "..o...o...o...o."}
        if bar == 46:
            r["snare"] = "........X...xxXX"
        return r
    return {}


CRASH_BARS = (7, 9, 11, 17, 19, 33, 37, 39, 41, 42, 43, 47)


def _roll(b0: float, b1: float, step: float, v0: float, v1: float) -> Part:
    n = int(round((b1 - b0) / step))
    return Part([Note(b0 + i * step, step * 0.8, drums.KEYS["snare"], v0 + (v1 - v0) * i / max(n - 1, 1))
                 for i in range(n)])


def _drum_part() -> Part:
    p = Part()
    for bar in range(1, 49):
        rows = {k: v for k, v in _rows(bar).items() if v}
        if bar in CRASH_BARS:
            rows["crash"] = "X"
        if bar == 47:
            rows = {"kick": "X", "snare": "X", "crash": "X"}
        p += drums.pattern(rows, start=B(bar))
    p += _roll(B(5), B(6), 0.5, 0.3, 0.5) + _roll(B(6), B(6, 3), 0.25, 0.5, 0.75) + _roll(B(6, 3), 23.5, 0.125, 0.75, 1.0)
    p += _roll(B(35), B(36), 0.5, 0.35, 0.55) + _roll(B(36), B(36, 3), 0.25, 0.55, 0.8) + _roll(B(36, 3), B(36, 4), 0.125, 0.8, 1.0)
    return p


DRUMS = _drum_part()
MUFFLED = Part([Note(b, 0.25, drums.KEYS["kick"], 0.9) for b in np.arange(B(3), 23.5, 1.0)])
KICKS = sorted([n.start for n in DRUMS if int(n.pitch) == drums.KEYS["kick"]])


def duck(ctx, depth, release=0.4):
    return fx.duck(ctx.n, ctx.grid, KICKS, depth, release_beats=release)


def drums_stem(ctx):
    rng = ctx.rng("drums")
    part = DRUMS.humanize(rng, ctx.grid, ms=2.5, vel=0.04)
    kit = drums.kit(levels={"snare": 1.0, "clap": 0.7, "crash": 0.6, "kick": 1.1, "chh": 0.4, "ohh": 0.35,
                            "tamb": 0.35, "rim": 0.5, "shaker": 0.35, "tom_hi": 0.8, "tom_mid": 0.8, "tom_lo": 0.9},
                    kick={"decay": 0.4, "drive": 2.6, "f0": 170, "f1": 48, "click": 0.8},
                    snare={"decay": 0.2, "tone": 0.45, "snap": 1.0}, clap={"spread": 0.014})
    x = ctx.play(part, kit, "kit")
    body = part.where(lambda n: int(n.pitch) == drums.KEYS["snare"] and n.vel > 0.6 and n.start >= 24)
    x = x + 0.4 * ctx.gm(body, drums=True, kit="power")
    x = fx.reverb(fx.saturate(fx.compress(x, -20, 5, 3, 70, 4, mix=0.55), 5, 0.4), 0.35, wet=0.1, hp_hz=400)
    muff = ctx.play(MUFFLED, drums.kit(kick={"decay": 0.5, "drive": 1.8, "f0": 120, "f1": 45}), "muff")
    muff = fx.lp(muff, env(ctx, [(B(3), 160), (B(5), 220), (23.5, 900)], "exp"))
    hats_in = env(ctx, [(B(3), 0.45), (B(5), 0.6), (23.5, 1.0), (24, 1.0)])
    return x * hats_in + 1.4 * muff


# ------------------------------------------------------------------ bass

_RIFF = (("X.xx.x.xX.x.xx.x", [0, 0, 12, 0, 7, 0, 12, 0, 7]),
         ("X..xX..xX.x.X.xx", [0, 12, 0, 0, 7, 0, 12, 0]))
RIFF_BARS = list(range(5, 23)) + list(range(33, 41))


def _riff_part() -> Part:
    out = Part()
    for bar in RIFF_BARS:
        r = root(bar)
        pat, offs = _RIFF[bar % 2]
        if bar in (5, 33):
            pat, offs = "X.......X.......", [0, 0]
        if bar == 6:
            pat, offs = "X.x.X.x.X.x.X.x.", [0, 0, 12, 0, 7, 0, 12, 0]
        p = steps(pat, [r + o for o in offs], start=B(bar)).gate(0.75)
        nxt = root(bar + 1)
        if len(p) > 3 and bar not in (6, 22, 40):
            p[-1].pitch = nxt - 1 if nxt % 12 in (4, 11) else nxt + 2
        out += p
    return out


def _pulse_part(bars, oct_pulse=True) -> Part:
    """« Ligne droite » octave-pulse bass (8ths, root / octave) on E2-register roots."""
    out = Part()
    for bar in bars:
        r = root(bar) - 12 if root(bar) > 39 else root(bar)
        out += steps("x.x.x.x.x.x.x.x.", [r, r + 12] * 4 if oct_pulse else r, start=B(bar)).gate(0.55)
    return out


def bass_stem(ctx):
    rng = ctx.rng("bass")
    cut = Curve([(B(5), 180), (23.5, 900), (24, 650), (B(11), 750), (B(23), 800), (B(33), 260), (B(35), 450),
                 (B(37), 1400), (B(41), 1100)], "exp")
    riff = _riff_part().humanize(rng, ctx.grid, ms=2, vel=0.04)
    saw = ctx.play(riff, synths.analog_bass("saw", cutoff=300, env_amt=1800, res=1.4, drive=3.0, sub=0.35,
                                            decay=0.12, glide=0.02), "riff", auto={"cutoff": cut})
    sq = ctx.play(riff.transpose(12).vel(0.8), synths.analog_bass("square", cutoff=500, env_amt=2400, res=0.9,
                                                                  drive=2.0, sub=0.0, decay=0.08), "riff_hi",
                  auto={"cutoff": cut})
    x = fx.saturate(saw + 0.35 * fx.haas(sq, 11), 10, 0.7, asym=0.15)
    x = 0.8 * x + 0.2 * fx.bitcrush(x, 7)
    # Ligne droite pulse: breakdown (filtered), podium bar 42, end card
    pcut = Curve([(B(23), 280), (B(31), 520), (B(33), 300), (B(42), 900), (B(43), 520), (B(47), 700)], "exp")
    pulse = _pulse_part(list(range(23, 33)) + [42] + list(range(43, 47))).humanize(rng, ctx.grid, ms=2, vel=0.04)
    pl = ctx.play(pulse, synths.analog_bass("saw", cutoff=300, env_amt=800, decay=0.09, res=1.1, sub=0.0,
                                            drive=2.0, keytrack=0.3, gain=0.7), "pulse", auto={"cutoff": pcut})
    sub = Part()
    for bar in range(1, 48):
        s, r = sect(bar), root(bar)
        if s == "intro" and bar == 1:
            sub.append(Note(0, 8, 28, 0.8))
        elif s == "pulse":
            sub += steps("x...x...x...x...", 28, start=B(bar), vel=0.7).gate(0.9)
        elif s in ("B", "end"):
            sub += steps("x.......x.......", r, start=B(bar), vel=0.8).gate(0.9)
        elif s == "pod" and bar == 41:
            sub += Part([Note(B(41), 1.4, 36, 1.0), Note(B(41, 2.5), 0.4, 36, 0.9), Note(B(41, 3), 2, 38, 1.0)])
        elif s == "button":
            sub.append(Note(B(47), 6, 28, 1.0))
        elif s not in ("intro", "build1") or bar == 6:
            sub += steps("x.o.x.o.x.o.x.o.", r, start=B(bar), vel=0.85).gate(0.7)
    sb = ctx.play(sub, synths.sub_bass(harm=0.3, drive=1.6, r=0.3), "sub")
    sb = sb * env(ctx, [(0, 0.0), (2, 1.0)])
    x = (x + 0.9 * pl) * duck(ctx, -6) + 0.8 * sb * duck(ctx, -3, 0.3)
    return fx.mono_below(fx.compress(fx.eq(x, peaks=[(900, 2, 1.0), (250, -2, 1.2)], lp_hz=7000), -16, 4, 4, 60), 120)


# ------------------------------------------------------------------ harmony

def _ld_arp(bars) -> Part:
    """« Ligne droite » 16th pluck arpeggio (pattern 0121 / 01230121)."""
    out = Part()
    for bar in bars:
        pat = "01230121" if 29 <= bar <= 40 else "0121"
        out += arp([CHORDS[bar - 1]], pat, 0.25, 4, octave=4, octaves=2, gate=0.7, vel=0.6, start=B(bar)
                   ).with_p(cutoff=3600 if 37 <= bar <= 40 else 1600 + 140 * ((bar - 23) % 10))
    return out.accent(1.0, 0.2)


def harmony_stem(ctx):
    rng = ctx.rng("harm")
    syms = list(CHORDS[:46]) + ["Em"]
    pad_p = chords(syms, 4, 3, vel=0.6, center=59)
    pad_p = Part([n for n in pad_p if not (B(41) <= n.start < B(42))]) + chords(["C", "D"], 2, 3, vel=0.6, center=59, start=B(41))
    for n in pad_p:
        if n.start >= B(47):
            n.dur = 6.0
    cut = Curve([(0, 380), (B(5), 700), (23.5, 1800), (24, 1200), (B(11), 1000), (B(23), 900), (B(31), 1600),
                 (B(33), 900), (B(37), 2600), (B(41), 2400), (B(43), 1500), (B(48), 900)], "exp")
    pad = ctx.play(pad_p, synths.supersaw_pad(voices=7, detune=18, a=0.3, r=1.6), "pad", auto={"cutoff": cut})
    strings = ctx.play(chords(syms, 4, 4, vel=0.45, center=71).where(lambda n: n.start >= B(23)),
                       synths.strings_pad(cutoff=3200, gain=0.35), "str")
    plk = _riff_part().transpose(12).vel(0.8).where(lambda n: n.start < B(23) or n.start >= B(33))
    plk = ctx.play(plk.humanize(rng, ctx.grid, ms=3, vel=0.05), leads.pluck("saw", cutoff=2200, decay=0.18, res=1.3), "plk")
    plk = fx.lp(plk, env(ctx, [(B(3), 600), (23.5, 2400), (24, 1200), (B(23), 1200), (B(33), 700), (B(37), 3000)], "exp"))
    ep = Part()
    for bar in list(range(25, 33)) + list(range(43, 47)):
        ep += chords([CHORDS[bar - 1]], 4, 4, rhythm="x.....x.....x...", vel=0.5, center=64, start=B(bar))
    epx = ctx.play(ep.humanize(rng, ctx.grid, ms=5, vel=0.06), synths.epiano(bark=0.25, decay=1.2), "ep")
    arpx = ctx.play(_ld_arp(list(range(23, 33)) + list(range(37, 41)) + list(range(43, 47))).humanize(rng, ctx.grid, ms=1.5, vel=0.04),
                    leads.pluck("saw", cutoff=2400, decay=0.18, res=1.4), "arp")
    ir = fx.make_ir(ctx.rng("hall"), 3.2)
    pad_g = env(ctx, [(0, 0.0), (2, 0.55), (B(5), 0.7), (23.5, 1.0), (24, 0.8), (B(11), 0.55), (B(23), 0.9),
                      (B(33), 0.7), (B(37), 0.75), (B(43), 1.0)])
    plk_g = env(ctx, [(0, 0.0), (B(3), 0.0), (B(3) + 0.01, 0.5), (B(5), 0.7), (B(7), 0.5), (B(23), 0.0),
                      (B(33), 0.4), (B(37), 0.45)], "step")
    x = (pad * pad_g + 0.6 * strings) * duck(ctx, -3) + fx.width(plk, 1.3) * plk_g
    x = x + 0.5 * epx + 0.55 * fx.width(arpx * duck(ctx, -5), 1.3)
    x = fx.delay(x, ctx.grid, 0.75, 0.35, 0.18, pingpong=True, tone_hz=2800)
    return fx.conv_reverb(x, ir, 0.3)


# ------------------------------------------------------------------ stabs

STAB_RH = {7: "X-------........", 8: "X.....X...X.....", 9: "X-------........", 10: "X.....X...X.X.X.",
           22: "X..X..X.........", 35: "X.......X.......", 36: "X.X.X.X.X.X.....", 41: "X-----X-X-------",
           42: "X---------------", 47: "X-------........"}


def _stab_part() -> Part:
    out = Part()
    for bar in list(range(7, 23)) + [35, 36] + list(range(37, 43)) + [47]:
        rh = STAB_RH.get(bar, "X..X..X.X..X..X." if 37 <= bar <= 40 else "X..X..X...X.X...")
        for h in steps(rh, 0, start=B(bar)):
            c = CHORDS[bar - 1] if bar != 41 or h.start < B(41, 3) else "D"
            r = POWER[c[0]]
            for p in (r, r + 7, r + 12):
                out.append(Note(h.start, h.dur * 0.85, p, h.vel * 0.9))
    return out


def stabs_stem(ctx):
    part = _stab_part()
    syn = ctx.play(part, synths.supersaw_pad(voices=5, detune=22, cutoff=3200, res=1.0, a=0.004, d=0.25, s=0.6,
                                             r=0.2, gain=0.5), "stab")
    gtr = ctx.gm(part.transpose(-12).vel(0.9), program="dist_guitar", tail_beats=8)
    brass_p = (chords(["C"], 4, 4, vel=0.95, center=67, start=B(9)) + chords(["C", "D"], 2, 4, vel=0.95, center=67, start=B(41))
               + chords(["B"], 4, 4, vel=1.0, center=68, start=B(42)) + chords(["Em"], 3, 4, vel=0.9, center=67, start=B(47)))
    br = ctx.play(brass_p, leads.brass(players=6), "brass")
    x = fx.saturate(syn, 9, 0.8) + 0.7 * gtr
    x = x * duck(ctx, -4, 0.3) + 0.9 * br
    return fx.reverb(fx.compress(fx.eq(x, hp_hz=90, peaks=[(2500, 2, 1.0)]), -18, 3, 5, 120), 0.5, wet=0.15)


# ------------------------------------------------------------------ lead

SIREN_A = "E5/1 B5/3 E5/1 B5/2 D6/1 G5/2 E5/2 F#5/2 A5/1 B5/1"                      # 7-10
SIREN_HOOK = ("E5/0.5 G5/0.5 B5/1 A5/0.5 G5/0.5 E5/1 D5/0.5 E5/0.5 G5/1.5 r/1.5 "         # 11-18
              "E5/0.5 G5/0.5 C6/1 B5/0.5 G5/0.5 E5/1 F#5/1 A5/1 D6/2 "
              "E5/0.5 G5/0.5 B5/1 A5/0.5 G5/0.5 E5/1 D5/0.5 E5/0.5 G5/1 B5/2 "
              "C6/1 B5/0.5 A5/0.5 E5/2 D#5/1 F#5/1 B5/2")
SIREN_RISE = "G5/2 E5/2 F#5/2 A5/2 B5/4 D#6/2 F#6/2"                                   # 19-22
SIREN_CLIMAX = ("E5/0.5 G5/0.5 B5/1 A5/0.5 G5/0.5 E5/1 D5/0.5 E5/0.5 G5/1.5 r/1.5 "      # 37-40
                "E5/0.5 G5/0.5 C6/1 B5/0.5 G5/0.5 E5/1 F#5/1 A5/1 D6/2")
FANFARE = "G5/1.5 G5/0.5 A5/2 B5/1 D#6/1 F#6/2"                                        # 41-42
# « Ligne droite » hook, F# minor -> E minor (Em C G D, one chord per bar)
THEME = ("B4/1.5 A4/0.5 G4/1 B4/1 C5/3 D5/0.5 C5/0.5 B4/1.5 G4/0.5 D4/1 G4/1 A4/3 r/1 "
         "B4/1.5 A4/0.5 G4/1 B4/1 E5/2 D5/1 C5/1 D5/1.5 B4/0.5 G4/1 B4/1 A4/2 F#4/1 A4/1")
THEME_END = "B4/1.5 A4/0.5 G4/1 B4/1 C5/3 D5/0.5 C5/0.5 B4/1.5 G4/0.5 D4/1 G4/1 A4/2 B4/1 D5/1 E5/6"


def lead_stem(ctx):
    rng = ctx.rng("lead")
    siren = Part()
    for txt, bar, glide in ((SIREN_A, 7, 0.28), (SIREN_HOOK, 11, 0.05), (SIREN_RISE, 19, 0.2),
                            (SIREN_CLIMAX, 37, 0.05), (FANFARE, 41, 0.08)):
        siren += line(txt, vel=0.8, start=B(bar)).with_p(glide=glide)
    siren = siren.humanize(rng, ctx.grid, ms=4, vel=0.05)
    sx = ctx.play(siren, leads.synth_lead("square", detune=9, cutoff=3000, res=1.1, env_amt=1500, vib_cents=28,
                                          vib_rate=6.8, vib_delay=0.12, drive=1.8, gain=0.45), "siren", legato=True)
    low = ctx.play(siren.transpose(-12).vel(0.7), leads.synth_lead("saw", cutoff=1800, vib_cents=10, gain=0.3),
                   "siren_low", legato=True)
    sx = fx.saturate(sx + 0.4 * low, 4, 0.5)
    theme = (line(THEME, start=B(25)) + line(THEME_END, start=B(43))).humanize(rng, ctx.grid, ms=3, vel=0.04)
    saw = leads.synth_lead("saw", detune=9, cutoff=3400, res=1.0, vib_cents=14, vib_rate=5.5, vib_delay=0.25,
                           glide=0.05, drive=1.4)
    tx = ctx.play(theme.transpose(12), saw, "theme", legato=True)
    tl = ctx.play(theme.vel(0.6), leads.synth_lead("square", detune=5, cutoff=1800), "theme_low", legato=True)
    bell = ctx.play(line(THEME_END, start=B(43)).transpose(12).vel(0.5), synths.bell(decay=1.2), "bell")
    shadow = ctx.play(line(SIREN_CLIMAX, start=B(37)).transpose(-12).vel(0.7), saw, "shadow", legato=True)
    y = sx + 0.9 * (tx + 0.35 * tl + 0.2 * bell) + 0.35 * shadow
    y = fx.delay(fx.eq(y, hp_hz=200, peaks=[(3500, -2, 1.5)]), ctx.grid, 0.75, 0.3, 0.22, pingpong=True, tone_hz=3500)
    return fx.mono_below(fx.reverb(y, 0.7, wet=0.22, predelay_ms=20), 150)


# ------------------------------------------------------------------ hits (SFX layer)

def hits_stem(ctx):
    r = ctx.rng
    x = ctx.silence()
    beat = ctx.grid.beat_s
    # engines idling on the grid (bars 1-6), a blip on 2.1 (« Départ ! »)
    idle_s = ctx.grid.sec(23.5)
    cars = [sfx.engine(r("car", i), sfx.idle_rpm(r("rpm", i), idle_s, 36 + 3 * i), 0.5) for i in range(3)]
    idle = np.stack([cars[0] + 0.5 * cars[2], cars[1] + 0.5 * cars[2]])
    idle *= env(ctx, [(0, 0.0), (2, 0.7), (B(3), 0.55), (B(5), 0.45), (23.5, 0.3)])[:idle.shape[1]]
    x = ctx.place(fx.lp(idle, 1400), 0, out=x)
    x = ctx.place(sfx.rev(r("blip"), 1.1, 40, 150, gain=0.9) * np.linspace(1, 0.2, sfx.osc.n_of(1.1)), B(2), out=x)
    x = ctx.place(sfx.clack(r("clack"), 0.9), B(3), out=x)
    for i, b in enumerate((B(5), B(5, 3), B(6), B(6, 3))):
        x = ctx.place(sfx.tick(r("tick", i), 0.5, pan=(-0.3, 0.3)[i % 2]), b, out=x)
    # 5.1 -> 6.4.5: noise riser + engine rev (shift at 6.1), stops dead for the gap
    x = ctx.place(leads.riser(r("r1"), ctx.grid.sec(7.5), f0=250, f1=7000, tone_hz=165, gain=0.7), 23.5, end=True, out=x)
    x = ctx.place(sfx.rev(r("rev1"), ctx.grid.sec(7.5), 42, 280, shifts=(0.55,), gain=0.55), 23.5, end=True, out=x)
    # impacts (relative sizes)
    for b, g, f0 in ((B(7), 1.0, 110), (B(9), 0.45, 140), (B(11), 0.55, 110), (B(17), 0.85, 100), (B(23), 0.45, 90),
                     (B(37), 1.0, 105), (B(41), 0.95, 100), (B(43), 0.4, 90), (B(47), 1.0, 85)):
        x = ctx.place(leads.impact(r("imp", b), 2.5 if b < B(47) else 3.0, f0=f0, gain=g), b, out=x)
    # the DROP (7.1) on top: a second, tighter boom + a forward crash (bigger than the build)
    x = ctx.place(leads.impact(r("drop2"), 1.6, f0=75, f1=40, gain=0.75), B(7), out=x)
    x = ctx.place(np.ascontiguousarray(sfx.reverse_cymbal(r("drop_cr"), 2.2, gain=1.0)[:, ::-1]), B(7), out=x)
    # reverse cymbals into hits (length in beats)
    for b, n in ((B(9), 4), (B(11), 2), (B(17), 2), (B(33), 4), (B(37), 2), (B(41), 2), (B(43), 4), (B(47), 2)):
        x = ctx.place(sfx.reverse_cymbal(r("rc", b), ctx.grid.sec(n), gain=0.9), b, end=True, out=x)
    # whooshes on cuts / whip-pans (peak on the cut)
    for b, g in ((B(13), 0.35), (B(15), 0.3), (B(19), 0.8), (B(21), 0.3), (B(25), 0.3), (B(27), 0.25), (B(28), 0.25),
                 (B(30), 0.3), (B(32), 0.25), (B(33, 3), 0.45), (B(34), 0.45), (B(34, 3), 0.45), (B(35), 0.8),
                 (B(45), 0.25)):
        w = sfx.whoosh(r("wh", b), 0.7, gain=g)
        x = ctx.place(w, b - 0.5 * 0.7 / beat, out=x)
    x = ctx.place(sfx.rev(r("adr"), 1.2, 50, 170, gain=0.35) * np.linspace(1, 0.3, sfx.osc.n_of(1.2)), B(21, 3), out=x)
    # 35.1 -> 37.1 build: riser + engine rev with a gear shift on 36.1
    x = ctx.place(leads.riser(r("r2"), ctx.grid.sec(8), f0=200, f1=8000, tone_hz=165, gain=0.75), B(37), end=True, out=x)
    x = ctx.place(sfx.rev(r("rev2"), ctx.grid.sec(8), 45, 300, shifts=(0.5,), gain=0.6), B(37), end=True, out=x)
    # photo finish: Léa over the line on 39.1, Inès pulls up beside her on 40.3.4
    for i, b in enumerate((B(39), B(40, 3.4))):
        x = ctx.place(sfx.pass_by(r("pass", i), 1.4, 220 - 12 * i, 0.55, 1 if i == 0 else -1), b - 0.7 / beat, out=x)
    x = ctx.place(leads.downlifter(r("down"), ctx.grid.bar_s * 2, gain=0.5), B(23), out=x)
    return fx.reverb(x, 0.8, wet=0.22)


def _tone(fn, low_db=0.0, air_db=0.0, wide=1.0):
    """Mix balance for laptops / phones: -low_db shelf under 60 Hz, air shelf over 9 kHz,
    side width (lows kept mono)."""
    def stem(ctx):
        y = fx.eq(fn(ctx), low_hz=60, low_db=low_db, high_hz=9000, high_db=air_db)
        return fx.mono_below(fx.width(y, wide), 150) if wide != 1.0 else y
    return stem


STEMS = {"drums": _tone(drums_stem, -2.0, 2.5), "bass": _tone(bass_stem, -2.0),
         "harmony": _tone(harmony_stem, 0.0, 1.0, 1.6), "stabs": _tone(stabs_stem, 0.0, 1.5, 1.5),
         "lead": _tone(lead_stem, 0.0, 0.0, 1.2), "hits": _tone(hits_stem, -2.0, 2.0)}


# ------------------------------------------------------------------ cue sheet (bar.beat -> event)

CUES = [
    {"bar": 1, "kind": "intro", "event": "Moteurs au ralenti + nappe grave (fondu 2 temps), pas de batterie"},
    {"bar": 2, "kind": "accent", "event": "Coup de gaz (« Départ ! »)"},
    {"bar": 3, "kind": "pulse", "event": "Kick sourd en noires + charley ; clac du levier"},
    {"bar": 5, "kind": "build", "event": "Riser 2 mesures + régime moteur + roulement ; tic de carte"},
    {"bar": 5, "beat": 3, "kind": "tick", "event": "Tic de carte"},
    {"bar": 6, "kind": "tick", "event": "Tic de carte ; changement de rapport (rev)"},
    {"bar": 6, "beat": 3, "kind": "tick", "event": "Tic (total VITESSE)"},
    {"bar": 6, "beat": 4.5, "kind": "silence", "event": "Coupure nette : 1/2 temps de silence"},
    {"bar": 7, "kind": "drop", "event": "DROP titre : impact + crash + riff + basse pleine"},
    {"bar": 9, "kind": "accent", "event": "Tagline : stab cuivres/synth + crash + cymbale inversée"},
    {"bar": 11, "kind": "section_A", "event": "Groove complet, mélodie sirène ; impact moyen"},
    {"bar": 13, "kind": "cut", "event": "Whoosh léger"},
    {"bar": 15, "kind": "cut", "event": "Whoosh léger"},
    {"bar": 17, "kind": "hit", "event": "IMPACT tête-à-queue + crash"},
    {"bar": 19, "kind": "whip_pan", "event": "Whoosh fort (aspiration) + crash"},
    {"bar": 21, "kind": "cut", "event": "Whoosh léger ; coup de gaz sur 21.3 (Adrénaline)"},
    {"bar": 21, "beat": 3, "kind": "accent", "event": "Coup de gaz (Adrénaline)"},
    {"bar": 23, "kind": "section_B", "event": "Breakdown : thème « Ligne droite », basse filtrée ; downlifter"},
    {"bar": 25, "kind": "cut", "event": "Mélodie du thème entre ; whoosh léger"},
    {"bar": 27, "kind": "cut", "event": "Whoosh léger"},
    {"bar": 28, "kind": "cut", "event": "Whoosh léger"},
    {"bar": 30, "kind": "cut", "event": "Whoosh léger"},
    {"bar": 32, "kind": "cut", "event": "Whoosh léger ; batterie minimale"},
    {"bar": 33, "kind": "reentry", "event": "Retour du kick + riff filtré ; crash"},
    {"bar": 33, "beat": 3, "kind": "whip_pan", "event": "Whoosh (pistes)"},
    {"bar": 34, "kind": "whip_pan", "event": "Whoosh (pistes) ; caisse claire revient"},
    {"bar": 34, "beat": 3, "kind": "whip_pan", "event": "Whoosh (pistes)"},
    {"bar": 35, "kind": "build", "event": "Whoosh + riser + régime moteur + roulement, filtre qui s'ouvre"},
    {"bar": 36, "kind": "build", "event": "Changement de rapport ; roulement en 16es puis 32es"},
    {"bar": 36, "beat": 4, "kind": "fill", "event": "Tom fill"},
    {"bar": 37, "kind": "hit_final_lap", "event": "HIT dernier tour : impact + crash, section C"},
    {"bar": 39, "kind": "accent", "event": "Crash (photo-finish)"},
    {"bar": 39, "kind": "pass_by", "event": "Léa passe la ligne"},
    {"bar": 40, "beat": 3.4, "kind": "pass_by", "event": "Inès arrive à sa hauteur"},
    {"bar": 41, "kind": "hit_podium", "event": "HIT podium : impact, crash, fanfare (Do - Ré | Si)"},
    {"bar": 43, "kind": "end_card", "event": "Résolution en mi mineur, thème « Ligne droite »"},
    {"bar": 45, "kind": "accent", "event": "Whoosh léger (ligne des fonctionnalités)"},
    {"bar": 47, "kind": "button", "event": "Coup final : impact + kick + crash + stab, puis queue"},
    {"bar": 48, "kind": "fade", "event": "Fondu de la queue ; silence numérique dès 79,8 s"},
    {"bar": 49, "kind": "end", "event": "Fin du fichier (80,000 s)"},
]
