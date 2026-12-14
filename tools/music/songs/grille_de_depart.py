"""« Grille de départ » — big-beat / electro-rock, start-line adrenaline (E minor, 135 BPM).

32 bars = 4 sections of 8 bars (A « Grille », B « Départ », C « Virage », D « Ligne droite»):
    A  Em Em Em Em Em Em C  D     riff alone on the tonic, siren whoops from bar 5
    B  Em G  C  D  Em G  Am B     hook on the siren lead, gang claps, stabs answer
    C  C  C  Am Am C  D  B  B     half-time stabs, long siren glides, snare build in bar 24
    D  Em G  C  D  Em G  C  B     everything, busier break and stabs, B major turnaround
Stems: hats (light ticking), breaks (breakbeat kit), sub (gentle sub pulse), riff
(distorted synth-bass riff), filtre (harmony: low-passed riff echo + dark pad + e-piano counter-line), stabs
(saturated power-chord synth + GM distortion guitar, risers / impacts), sirene (lead).
race_calm = hats + sub + filtre; race_tense = breaks + riff + stabs + sirene on top.

    python3 tools/music/render.py grille_de_depart --png
"""
import numpy as np

from seq import Curve, Note, Part, chords, line, steps
import drums
import fx
import leads
import synths

META = {
    "id": "grille_de_depart", "title_fr": "Grille de départ",
    "theme": "big-beat électro-rock, l'adrénaline de la ligne de départ",
    "bpm": 135, "key": "E minor", "bars": 32, "beats_per_bar": 4, "seed": 132,
    "default_context": "menu", "transition_s": 1.0,
}
LOOP = 128.0
SECTIONS = "ABCD"
# One chord per bar (32 bars); bass roots in the E2 register (B and C sit low).
CHORDS = ("Em Em Em Em Em Em C D  Em G C D Em G Am B  "
          "C C Am Am C D B B  Em G C D Em G C B").split()
ROOT = {"E": 40, "G": 43, "A": 45, "B": 35, "C": 36, "D": 38}
ROOTS = [ROOT[c[0]] for c in CHORDS]
POWER = {"E": 52, "G": 55, "A": 57, "B": 47, "C": 48, "D": 50}   # power-chord roots (E3 area)

# ------------------------------------------------------------------ shared rhythm

def _break_bar(bar: int) -> dict:
    """Breakbeat rows for one bar (16ths): two alternating grooves, fills every 4/8 bars."""
    sec, k = divmod(bar, 8)
    a = {"kick": "X.x.......X..x..", "snare": "....X..g.g..X..g"}
    b = {"kick": "X.........XX....", "snare": "....X..g...gX.g."}
    rows = dict(a if k % 2 == 0 else b)
    if sec == 3:                                        # D: busier kick
        rows["kick"] = "X.x...x...X..x.x" if k % 2 == 0 else "X..x......XX..x."
    if sec == 2 and k < 6:                              # C: half-time feel
        rows = {"kick": "X.....x...x.....", "snare": "........X......g"}
    if k == 7:                                          # fill into the next section
        rows["kick"] = "X.x.....X......."
        rows["snare"] = "....X...gxgxXxXX" if sec != 1 else "....X.g.X.g.XoXX"
        rows["tom_hi"] = "........x.x....."
        rows["tom_lo"] = "..........x.x..."
    elif k == 3:                                        # small fill
        rows["snare"] = rows["snare"][:12] + "XgxX"
    if sec == 2 and k == 7:                             # build into D: snare roll
        rows = {"kick": "X...X...X...X...", "snare": "x.x.x.x.xxxxXXXX"}
    return rows


def _break_part() -> Part:
    out = Part()
    for bar in range(32):
        out += drums.pattern(_break_bar(bar), start=4 * bar, loop_beats=LOOP)
    return out


BREAK = _break_part()
KICKS = [n.start for n in BREAK if int(n.pitch) == drums.KEYS["kick"]]


def _duck(ctx, depth: float, release: float = 0.4):
    return fx.duck(ctx.n, ctx.grid, KICKS, depth, release_beats=release, loop_beats=LOOP)


def _sect(beat: float) -> int:
    return int(beat // 32)


# ------------------------------------------------------------------ stems

def hats_stem(ctx):
    """Light layer (calm): ticking 8th hats, soft shaker, rim on 2/4 in B/D, ride bell in C.
    Kept dark and sparse on purpose; the 16th hats live in the breaks stem."""
    part = Part()
    for bar in range(32):
        sec, k = divmod(bar, 8)
        rows = {"chh": "x.o.x.o.x.o.x.o." if sec != 2 else "x...o...x...o.o.",
                "shaker": "..g...g...g...g." if sec in (0, 2) else "..o...o...o...o."}
        if sec in (1, 3):
            rows["rim"] = "....o.......o..."
        if sec == 2:
            rows["ride_bell"] = "..o...o...o...o."
        if k == 7:
            rows["chh"] = rows["chh"][:12] + "oooo"
        part += drums.pattern(rows, start=4 * bar, loop_beats=LOOP)
    part = part.swing(0.08).humanize(ctx.rng("hats"), ctx.grid, ms=3, vel=0.07)
    kit = drums.kit(levels={"chh": 0.55, "shaker": 0.4, "rim": 0.5, "ride_bell": 0.2},
                    chh={"decay": 0.03, "tune": -3})
    x = ctx.play(part, kit, "hats")
    return ctx.fx(x, lambda y: fx.reverb(fx.compress(fx.eq(y, hp_hz=300, high_hz=7000, high_db=-9, lp_hz=10000),
                                                     -30, 3, 1, 60, 0, mix=0.7), 0.3, wet=0.12))


def breaks_stem(ctx):
    """Full kit: breakbeat with fills, gang claps on the backbeat in B/D, crashes."""
    part = BREAK
    clap = Part()
    for bar in list(range(8, 16)) + list(range(24, 32)):
        clap += drums.pattern({"clap": "....X.......X..."}, start=4 * bar)
    crash = drums.pattern({"crash": "X"}).repeat(4, 32) + drums.pattern({"crash": "x"}, start=48)
    hats = Part()
    for bar in range(32):
        sec, k = divmod(bar, 8)
        row = {"chh": "xgoxxgoxxgoxxgox" if sec != 2 or k == 7 else "..x...x...x...x.",
               "ohh": "..............x." if k % 2 else "........"}
        if sec == 3:
            row["tamb"] = "....x.......x..."
        hats += drums.pattern(row, start=4 * bar, loop_beats=LOOP)
    toms = Part()
    for bar in (7, 15, 23, 31):
        toms += drums.pattern({"tom_mid": "..........x.x...", "tom_lo": "............x.x."}, start=4 * bar)
    part = (part + clap + crash + toms + hats.swing(0.08)).humanize(ctx.rng("brk"), ctx.grid, ms=3, vel=0.05)
    kit = drums.kit(levels={"snare": 1.0, "clap": 0.7, "crash": 0.55, "kick": 1.1, "chh": 0.4, "ohh": 0.35,
                            "tamb": 0.35},
                    kick={"decay": 0.38, "drive": 2.6, "f0": 170, "f1": 50, "click": 0.8},
                    snare={"decay": 0.2, "tone": 0.45, "snap": 1.0}, clap={"spread": 0.014})
    x = ctx.play(part, kit, "breaks")
    backbeat = part.where(lambda n: int(n.pitch) == drums.KEYS["snare"] and n.vel > 0.6)  # GM body layer
    x = x + 0.4 * ctx.gm(backbeat, drums=True, kit="power")
    # big-beat squash: parallel crush + saturation, room
    return ctx.fx(x, lambda y: fx.reverb(fx.saturate(fx.compress(y, -20, 5, 3, 70, 4, mix=0.55), 5, 0.4),
                                         0.35, wet=0.1, hp_hz=400))


def sub_stem(ctx):
    """Gentle sub pulse: 8ths on the bar root, soft offbeats, short gates."""
    part = Part()
    for bar, r in enumerate(ROOTS):
        pat = "x.o.x.o.x.o.x.o." if _sect(4 * bar) != 2 else "x---o.o.x---o.o."
        part += steps(pat, r, start=4 * bar, vel=0.85).gate(0.7)
    x = ctx.play(part, synths.sub_bass(harm=0.3, drive=1.6, r=0.05), "sub")
    return ctx.fx(x * _duck(ctx, -3, 0.3), lambda y: fx.mono_below(fx.lp(y, 400), 200))


_RIFF = (("X.xx.x.xX.x.xx.x", [0, 0, 12, 0, 7, 0, 12, 0, 7]),
         ("X..xX..xX.x.X.xx", [0, 12, 0, 0, 7, 0, 12, 0]))


def _riff_part(octave_shift: int = 0) -> Part:
    """Main riff: two alternating bar figures on the bar root (only root/5th/octave so it
    fits every chord), last 16th = approach note into the next bar's root."""
    out = Part()
    for bar, r in enumerate(ROOTS):
        pat, offs = _RIFF[bar % 2]
        if _sect(4 * bar) == 2 and bar % 8 < 6:
            pat, offs = "X-------x.x.x.xx", [0, 0, 12, 0, 7, 0]
        nxt = ROOTS[(bar + 1) % 32]
        p = steps(pat, [r + o for o in offs], start=4 * bar).gate(0.75)
        p[-1].pitch = nxt - 1 if nxt % 12 in (4, 11) else nxt + 2     # leading / upper neighbour
        out += p
    return out.transpose(12 * octave_shift)


def riff_stem(ctx):
    """Distorted synth-bass riff: saw + square stack, resonant LP opening per section,
    heavy saturation and a bit of crush, ducked by the kick."""
    part = _riff_part().humanize(ctx.rng("riff"), ctx.grid, ms=2, vel=0.04)
    cut = Curve([(0, 260), (28, 500), (32, 380), (60, 700), (64, 300), (92, 600), (96, 520),
                 (124, 900), (128, 260)], "exp")
    saw = ctx.play(part, synths.analog_bass("saw", cutoff=300, env_amt=1800, res=1.4, drive=3.0,
                                            sub=0.35, decay=0.12, glide=0.02), "riff", auto={"cutoff": cut})
    sq = ctx.play(part.transpose(12).vel(0.8), synths.analog_bass("square", cutoff=500, env_amt=2400, res=0.9,
                                                                  drive=2.0, sub=0.0, decay=0.08), "riff_hi",
                  auto={"cutoff": cut})
    x = saw + 0.35 * fx.haas(sq, 11)
    x = fx.saturate(x, 10, 0.7, asym=0.15)
    x = 0.8 * x + 0.2 * fx.bitcrush(x, 7)
    return ctx.fx(x * _duck(ctx, -6), lambda y: fx.mono_below(
        fx.compress(fx.eq(y, peaks=[(900, 3, 1.0), (250, -2, 1.2)], lp_hz=7000), -16, 4, 4, 60), 120))


def filtre_stem(ctx):
    """Harmony: the riff an octave up on a pluck behind a closed low-pass with a dotted
    ping-pong echo (the calm "filtered riff"), plus a dark supersaw pad on the chords."""
    rif = _riff_part(1).vel(0.8).humanize(ctx.rng("filt"), ctx.grid, ms=3, vel=0.05)
    cut = Curve([(0, 700), (16, 1300), (32, 800), (64, 1600), (96, 900), (128, 700)], "smooth")
    pl = ctx.play(rif, leads.pluck("saw", cutoff=2200, decay=0.18, res=1.3), "filt", auto={"cutoff": cut})
    pl = fx.lp(pl, ctx.curve(cut) * 1.2)
    pad = ctx.play(chords(CHORDS, 4, 3, vel=0.55, center=59), synths.supersaw_pad(voices=5, a=0.3, r=1.0, cutoff=900),
                   "pad", auto={"cutoff": Curve([(0, 600), (60, 1400), (64, 800), (96, 1000), (124, 1800),
                                                 (128, 600)], "exp")})
    keys = ctx.play(_keys_part().humanize(ctx.rng("keys"), ctx.grid, ms=4, vel=0.04),
                    synths.epiano(bark=0.15, decay=2.0), "keys")
    x = fx.width(pl, 1.3) + 0.55 * pad + 0.45 * fx.width(keys, 1.2)
    return ctx.fx(x, lambda y: fx.reverb(fx.delay(y, ctx.grid, 0.75, 0.38, 0.28, pingpong=True, tone_hz=2500),
                                         0.55, wet=0.18))


# E-piano counter-line (chord tones, long notes) in A's second half, B and D: a mid-range
# top line for the calm mix (1-2 kHz, where it had nothing); the C section rests.
KEYS = {16: "E5/2 B4/2 D5/4 E5/4 F#5/2 A5/2",
        32: "B4/4 D5/4 E5/2 G5/2 F#5/4 G5/2 E5/2 D5/4 C5/2 E5/2 D#5/4",
        96: "E5/2 G5/2 B5/4 G5/2 E5/2 A5/2 F#5/2 G5/4 B5/2 G5/2 G5/2 E5/2 F#5/2 D#5/2"}


def _keys_part() -> Part:
    out = Part()
    for beat, txt in KEYS.items():
        out += line(txt, start=beat, vel=0.55)
    return out.gate(0.9)


def _stab_part() -> Part:
    rhythms = ("X.....X.........", "X..X..X...X.X...", "X-------X-------", "X..X..X.X..X..X.")
    out = Part()
    for bar, c in enumerate(CHORDS):
        sec, k = divmod(bar, 8)
        if sec == 0 and k < 4:
            rh = "X..............."
        elif sec == 2 and k == 7:
            rh = "X.X.X.X.X.X.X.X."              # 8th-note build into D
        else:
            rh = rhythms[sec]
        r = POWER[c[0]]
        for h in steps(rh, 0, start=4 * bar):
            for p in (r, r + 7, r + 12):
                out.append(Note(h.start, h.dur * 0.85, p, h.vel * (0.9 if sec != 2 else 0.75)))
    return out


def stabs_stem(ctx):
    """Drive layer: saturated power-chord supersaw stabs + GM distortion guitar, a riser
    into every section and an impact / downlifter on the section downbeats."""
    part = _stab_part()
    syn = ctx.play(part, synths.supersaw_pad(voices=5, detune=22, cutoff=3200, res=1.0, a=0.004, d=0.25, s=0.6,
                                             r=0.12, gain=0.5), "stab")
    gtr = ctx.gm(part.transpose(-12).vel(0.9), program="dist_guitar")
    x = fx.saturate(syn, 9, 0.8) + 0.7 * gtr
    x = x * _duck(ctx, -4, 0.3)
    for s in range(4):
        x = ctx.place(leads.riser(ctx.rng("riser", s), ctx.grid.bar_s * (2 if s % 2 else 1), tone_hz=165,
                                  gain=0.5), 32 * (s + 1), end=True, out=x)
        x = ctx.place(leads.impact(ctx.rng("imp", s), 2.0, gain=0.7 if s % 2 == 0 else 0.45), 32 * s, out=x)
    x = ctx.place(leads.downlifter(ctx.rng("down"), ctx.grid.bar_s * 2), 66, out=x)
    return ctx.fx(x, lambda y: fx.reverb(fx.compress(fx.eq(y, hp_hz=90, peaks=[(2500, 2, 1.0)]), -18, 3, 5, 120),
                                         0.5, wet=0.15))


LEAD = {
    "A": "r/16 E5/1 B5/3 E5/1 B5/2 D6/1 G5/2 E5/2 F#5/2 A5/1 B5/1",
    "B": "E5/0.5 G5/0.5 B5/1 A5/0.5 G5/0.5 E5/1 D5/0.5 E5/0.5 G5/1.5 r/1.5 "
         "E5/0.5 G5/0.5 C6/1 B5/0.5 G5/0.5 E5/1 F#5/1 A5/1 D6/2 "
         "E5/0.5 G5/0.5 B5/1 A5/0.5 G5/0.5 E5/1 D5/0.5 E5/0.5 G5/1 B5/2 "
         "C6/1 B5/0.5 A5/0.5 E5/2 D#5/1 F#5/1 B5/2",
    "C": "E5/2 G5/2 C6/4 B5/2 A5/2 E5/4 G5/2 E5/2 F#5/2 A5/2 B5/4 D#6/2 F#6/2",
    "D": "E5/0.5 G5/0.5 B5/1 A5/0.5 G5/0.5 E5/1 D5/0.5 E5/0.5 G5/1.5 r/1.5 "
         "E5/0.5 G5/0.5 C6/1 B5/0.5 G5/0.5 E5/1 F#5/1 A5/1 D6/2 "
         "E5/0.5 G5/0.5 B5/1 D6/1 B5/1 D6/2 B5/2 C6/1 B5/1 G5/1 E5/1 F#5/1 D#5/1 B4/1 r/1",
}


def sirene_stem(ctx):
    """Siren-like lead: detuned square pair with a fast warble, long glides in A/C
    (whoops), tight portamento for the B/D hook; octave-down saw shadow; echo + hall."""
    part = Part()
    for i, s in enumerate(SECTIONS):
        p = line(LEAD[s], vel=0.8).with_p(glide=0.28 if s in "AC" else 0.05)
        part += p.shift(32 * i)
    part = part.humanize(ctx.rng("lead"), ctx.grid, ms=4, vel=0.05)
    lead = ctx.play(part, leads.synth_lead("square", detune=9, cutoff=3000, res=1.1, env_amt=1500, vib_cents=28,
                                           vib_rate=6.8, vib_delay=0.12, drive=1.8, gain=0.45), "siren", legato=True)
    low = ctx.play(part.transpose(-12).vel(0.7), leads.synth_lead("saw", cutoff=1800, vib_cents=10, gain=0.3),
                   "siren_low", legato=True)
    x = fx.saturate(lead + 0.4 * low, 4, 0.5)
    return ctx.fx(x, lambda y: fx.mono_below(fx.reverb(fx.delay(fx.eq(y, hp_hz=250, peaks=[(3500, -2, 1.5)]), ctx.grid, 0.75, 0.3,
                                                  0.22, pingpong=True, tone_hz=3500), 0.65, wet=0.2), 150))   # no anti-phase lows


STEMS = {"hats": hats_stem, "breaks": breaks_stem, "sub": sub_stem, "riff": riff_stem,
         "filtre": filtre_stem, "stabs": stabs_stem, "sirene": sirene_stem}

# Relative levels inside each context (song_tres.py scales each context to its target).
# race_calm: darker hats under the filtered riff, pad and e-piano line.
MIXES = {
    "menu":       {"hats": 0.45, "breaks": 0.4, "sub": 0.4, "riff": 0.4, "filtre": 0.5, "stabs": 0.25, "sirene": 0.3},
    "lobby":      {"hats": 0.3, "breaks": 0.0, "sub": 0.45, "riff": 0.2, "filtre": 0.6, "stabs": 0.0, "sirene": 0.0},
    "garage":     {"hats": 0.4, "breaks": 0.3, "sub": 0.45, "riff": 0.35, "filtre": 0.5, "stabs": 0.12, "sirene": 0.0},
    "race_calm":  {"hats": 0.18, "breaks": 0.0, "sub": 0.35, "riff": 0.0, "filtre": 0.45, "stabs": 0.0, "sirene": 0.0},
    "final_lap_calm": {"hats": 0.25, "breaks": 0.1, "sub": 0.4, "riff": 0.15, "filtre": 0.45, "stabs": 0.0, "sirene": 0.0},
    "race_tense": {"hats": 0.35, "breaks": 0.7, "sub": 0.35, "riff": 0.62, "filtre": 0.25, "stabs": 0.5, "sirene": 0.5},
    "final_lap":  {"hats": 0.4, "breaks": 0.75, "sub": 0.4, "riff": 0.65, "filtre": 0.3, "stabs": 0.6, "sirene": 0.6},
    "podium":     {"hats": 0.4, "breaks": 0.45, "sub": 0.35, "riff": 0.3, "filtre": 0.5, "stabs": 0.5, "sirene": 0.45},
}
MIX_TRANSITIONS = {"podium": 2.0, "race_calm": 1.5}


# ------------------------------------------------------------------ stingers

def _hit(ctx, root: int, beats: float, vel: float = 1.0, name: str = "st"):
    part = Part([Note(0, beats, p, vel) for p in (root, root + 7, root + 12)])
    syn = ctx.play(part, synths.supersaw_pad(voices=5, detune=22, cutoff=3500, a=0.004, d=0.4, s=0.7, r=0.3,
                                             gain=0.5), name)
    return fx.saturate(syn, 8, 0.8)


def _add(out: np.ndarray, x: np.ndarray, start: int, gain: float = 1.0) -> None:
    """Adds a stereo one-shot into `out` at `start`, clipped to out's length."""
    m = min(x.shape[1], out.shape[1] - start)
    out[:, start:start + m] += gain * x[:, :m]


def _kick(ctx) -> np.ndarray:
    return ctx.play(drums.pattern({"kick": "X"}), drums.kit(kick={"drive": 2.6, "decay": 0.45}), "st_k")[:, :ctx.smp(4)]


def final_lap_stinger(ctx):
    """1-bar riser + siren whoop, then a 2-beat E5 power-chord hit with impact and kick."""
    bar = ctx.smp(4)
    out = np.zeros((2, bar + ctx.smp(8)))
    _add(out, leads.riser(ctx.rng("st_r"), ctx.grid.bar_s, tone_hz=165, gain=0.6), 0)
    whoop = Part([Note(0, 2, 76, 0.9, {"glide": 0.6}), Note(2, 2, 83, 0.9, {"glide": 0.6})])
    sir = ctx.play(whoop, leads.synth_lead("square", detune=9, vib_cents=28, vib_rate=6.8), "st_s", legato=True)
    _add(out, sir[:, :bar], 0, 0.5)
    _add(out, _hit(ctx, 52, 2.0, name="st_hit"), bar)
    _add(out, leads.impact(ctx.rng("st_i"), 2.5), bar, 0.7)
    _add(out, _kick(ctx), bar, 0.6)
    return fx.reverb(out, 0.6, wet=0.2)


def victory_stinger(ctx):
    """Rock cadence C5 - D5 - E major (Picardy third) with kick/snare hits and a crash, 3 bars."""
    out = np.zeros((2, ctx.smp(12)))
    for i, (r, b, d) in enumerate([(48, 0, 1.0), (50, 1.5, 1.0), (52, 3.0, 5.0)]):
        _add(out, _hit(ctx, r, d, name="vic%d" % i), ctx.smp(b))
    third = ctx.play(Part([Note(3, 5, 68, 0.8), Note(3, 5, 71, 0.8)]), leads.synth_lead("square", vib_cents=20),
                     "vic_lead")
    _add(out, third, 0, 0.4)
    dr = drums.pattern({"snare": "X.....X.....X...", "kick": "X.....X.....X...", "crash": "............X..."})
    _add(out, ctx.play(dr, drums.kit(kick={"drive": 2.4}), "vic_dr"), 0, 0.8)
    return fx.reverb(out, 0.7, wet=0.22)


STINGERS = {"final_lap": final_lap_stinger, "victory": victory_stinger}
