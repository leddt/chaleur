"""FluidSynth bridge: Part -> General MIDI file (mido) -> OFFLINE render -> (2, n) loop.

SAFETY: `_fluidsynth()` is the only place fluidsynth is invoked, and it always
uses `-a file -F <out>` (fast offline render to a file: never opens the sound
card) with `-ni` (no MIDI input, no shell). Never call fluidsynth any other way.

SoundFont: FluidR3_GM (MIT licence, Frank Wen et al.), pinned below. Rendered
audio may ship in the game.

Timing: events are shifted by a PREROLL (so notes at beat 0 and early humanized
notes are not clipped), the render is cropped by PREROLL + the measured synth
latency (calibrate(), cached), then the tail past the loop is wrapped onto the
start. FluidSynth dispatches MIDI events on 64-sample blocks (and the MIDI player
rounds to whole ms), so single notes may land up to ~1.5 ms off the grid; the
loop length itself is sample-exact. Don't phase-align a synth layer to a GM layer.

Renders are cached by content hash in build/music-cache/fluid/.
"""
from __future__ import annotations

import hashlib
import json
import os
import subprocess
import tempfile

import mido
import numpy as np

from engine import wrap
from recur import SR
from seq import Curve, Grid, Part

SF2_GM = "/usr/share/soundfonts/FluidR3_GM.sf2"
SF2_GS = "/usr/share/soundfonts/FluidR3_GS.sf2"
# Arch package soundfont-fluid 3.1-5; checked once (at latency calibration).
SF2_GM_SHA256 = "74594e8f4250680adf590507a306655a299935343583256f3b722c48a1bc1cb0"
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CACHE = os.path.join(ROOT, "build", "music-cache", "fluid")
TPB = 960                 # MIDI ticks per beat
PREROLL_S = 0.5
GAIN = 0.6                # fluidsynth master gain (float output, so no clipping)
CC_RATE = 64              # automation points per beat for Curve-driven CCs

# Handy GM programs (0-based). Drums: channel 9, program = kit.
PROGRAMS = {
    "piano": 0, "bright_piano": 1, "epiano": 4, "epiano2": 5, "harpsichord": 6, "clavinet": 7,
    "celesta": 8, "glockenspiel": 9, "vibraphone": 11, "marimba": 12, "drawbar_organ": 16,
    "perc_organ": 17, "rock_organ": 18, "church_organ": 19, "reed_organ": 20, "accordion": 21,
    "harmonica": 22, "bandoneon": 23, "nylon_guitar": 24, "steel_guitar": 25, "jazz_guitar": 26,
    "clean_guitar": 27, "muted_guitar": 28, "overdrive_guitar": 29, "dist_guitar": 30,
    "acoustic_bass": 32, "finger_bass": 33, "pick_bass": 34, "fretless_bass": 35,
    "slap_bass": 36, "slap_bass2": 37, "synth_bass": 38, "violin": 40, "viola": 41, "cello": 42,
    "contrabass": 43, "tremolo_strings": 44, "pizzicato": 45, "harp": 46, "timpani": 47,
    "strings": 48, "slow_strings": 49, "synth_strings": 50, "choir": 52, "orchestra_hit": 55,
    "trumpet": 56, "trombone": 57, "tuba": 58, "muted_trumpet": 59, "french_horn": 60,
    "brass_section": 61, "synth_brass": 62, "synth_brass2": 63, "alto_sax": 65, "tenor_sax": 66,
    "oboe": 68, "clarinet": 71, "piccolo": 72, "flute": 73, "recorder": 74, "pan_flute": 75,
    "whistle": 78, "ocarina": 79, "square_lead": 80, "saw_lead": 81, "banjo": 105,
    "fiddle": 110, "bagpipe": 109, "tinkle_bell": 112, "steel_drums": 114, "woodblock": 115,
}
KITS = {"standard": 0, "room": 8, "power": 16, "electronic": 24, "tr808": 25, "jazz": 32,
        "brush": 40, "orchestra": 48}


# ---------------------------------------------------------------- MIDI building

def _cc_events(beat_to_tick, cc: int, curve, loop_beats: float, channel: int):
    """CC messages from a Curve (sampled CC_RATE per beat, deduplicated) or a list of
    (beat, value) pairs."""
    if isinstance(curve, Curve):
        beats = np.arange(0, loop_beats + 1e-9, 1.0 / CC_RATE)
        vals = np.clip(np.round(curve.at(beats)), 0, 127).astype(int)
        pts = [(b, v) for i, (b, v) in enumerate(zip(beats, vals)) if i == 0 or v != vals[i - 1]]
    else:
        pts = list(curve)
    return [(beat_to_tick(b), mido.Message("control_change", channel=channel, control=cc,
                                           value=int(np.clip(v, 0, 127)))) for b, v in pts]


def build_midi(part: Part, grid: Grid, loop_beats: float, *, program: int = 0, bank: int = 0,
               channel: int = 0, cc: dict | None = None, bend: Curve | list | None = None,
               bend_range: int = 2, volume: int = 127, tail_beats: float = 8.0) -> mido.MidiFile:
    """One-track MIDI file. cc: {controller: Curve | [(beat, value)]}, e.g.
    {11: Curve(...)} expression, {1: ...} modulation (vibrato), {64: [...]} sustain.
    bend: semitones (Curve or [(beat, semis)]) within +/- bend_range.
    Note starts are wrapped into [0, loop_beats)."""
    pre = PREROLL_S / grid.beat_s

    def tick(b: float) -> int:
        return int(round((b + pre) * TPB))

    ev = []
    head = ([] if channel == 9 else [mido.Message("control_change", channel=channel, control=0, value=bank)])
    head += [mido.Message("program_change", channel=channel, program=program),
            mido.Message("control_change", channel=channel, control=7, value=volume),
            mido.Message("control_change", channel=channel, control=10, value=64),
            mido.Message("control_change", channel=channel, control=101, value=0),
            mido.Message("control_change", channel=channel, control=100, value=0),
            mido.Message("control_change", channel=channel, control=6, value=bend_range),
            mido.Message("control_change", channel=channel, control=38, value=0)]
    ev += [(0, m) for m in head]
    for ctl, curve in (cc or {}).items():
        ev += _cc_events(tick, ctl, curve, loop_beats, channel)
    if bend is not None:
        if isinstance(bend, Curve):
            beats = np.arange(0, loop_beats + 1e-9, 1.0 / CC_RATE)
            pts = list(zip(beats, bend.at(beats)))
        else:
            pts = list(bend)
        last = None
        for b, semis in pts:
            v = int(np.clip(round(semis / bend_range * 8191), -8192, 8191))
            if v != last:
                ev.append((tick(b), mido.Message("pitchwheel", channel=channel, pitch=v)))
                last = v
    for nt in part:
        if abs(nt.pitch - round(nt.pitch)) > 1e-6:
            raise ValueError("GM parts need integer pitches (got %s); use bend for microtones" % nt.pitch)
        s = nt.start % loop_beats
        on, off = tick(s), max(tick(s + nt.dur), tick(s) + 1)
        v = int(np.clip(round(nt.vel * 127), 1, 127))
        ev.append((on, mido.Message("note_on", channel=channel, note=int(round(nt.pitch)), velocity=v)))
        ev.append((off, mido.Message("note_off", channel=channel, note=int(round(nt.pitch)), velocity=0)))
    # note_off before note_on at equal ticks (re-strikes), CCs/program first.
    order = {"control_change": 0, "program_change": 0, "pitchwheel": 1, "note_off": 2, "note_on": 3}
    ev.sort(key=lambda e: (e[0], order[e[1].type]))
    mid = mido.MidiFile(ticks_per_beat=TPB)
    tr = mido.MidiTrack()
    mid.tracks.append(tr)
    tr.append(mido.MetaMessage("set_tempo", tempo=int(round(grid.beat_s * 1e6)), time=0))
    cur = 0
    for t, msg in ev:
        tr.append(msg.copy(time=t - cur))
        cur = t
    end = tick(loop_beats + tail_beats)
    tr.append(mido.MetaMessage("end_of_track", time=max(0, end - cur)))
    return mid


# ---------------------------------------------------------------- rendering

def _fluidsynth(mid_path: str, out_path: str, sf2: str, gain: float) -> None:
    """THE fluidsynth call: offline file render only (-F), float raw output."""
    cmd = ["fluidsynth", "-ni", "-q", "-R", "0", "-C", "0", "-g", str(gain),
           "-o", "audio.file.type=raw", "-o", "audio.file.format=float",
           "-o", "audio.file.endian=little", "-o", "synth.cpu-cores=1",
           "-a", "file", "-F", out_path, "-r", str(SR), sf2, mid_path]
    assert "-F" in cmd and "-a" in cmd
    env = dict(os.environ, JACK_NO_START_SERVER="1")
    subprocess.run(cmd, env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True)


def render_midi(mid: mido.MidiFile, sf2: str = SF2_GM, gain: float = GAIN) -> np.ndarray:
    """Renders a MIDI file offline (cached by content hash). Returns raw (2, m) float64
    including the preroll and synth latency."""
    with tempfile.TemporaryDirectory() as tmp:
        mpath = os.path.join(tmp, "in.mid")
        mid.save(mpath)
        with open(mpath, "rb") as f:
            data = f.read()
        st = os.stat(sf2)
        key = hashlib.sha256(data + repr((sf2, st.st_size, int(st.st_mtime), gain, SR)).encode()).hexdigest()[:24]
        os.makedirs(CACHE, exist_ok=True)
        cached = os.path.join(CACHE, key + ".npy")
        if os.path.exists(cached):
            return np.load(cached).astype(np.float64)
        opath = os.path.join(tmp, "out.raw")
        _fluidsynth(mpath, opath, sf2, gain)
        y = np.fromfile(opath, dtype="<f4").reshape(-1, 2).T
        tmp_npy = cached + ".%d.tmp.npy" % os.getpid()      # atomic: parallel stem workers
        np.save(tmp_npy, y.astype(np.float32))
        os.replace(tmp_npy, cached)
        return y.astype(np.float64)


def latency(sf2: str = SF2_GM) -> int:
    """Samples between an event's nominal time and the start of its sound (median over
    calibration hits of GM side-stick, measured once and cached)."""
    path = os.path.join(CACHE, "latency.json")
    tag = "%s:%d" % (sf2, os.stat(sf2).st_size)
    if os.path.exists(path):
        with open(path) as f:
            d = json.load(f)
        if d.get("tag") == tag:
            return int(d["samples"])
    if sf2 == SF2_GM:
        h = hashlib.sha256()
        with open(sf2, "rb") as f:
            for chunk in iter(lambda: f.read(1 << 22), b""):
                h.update(chunk)
        if h.hexdigest() != SF2_GM_SHA256:
            import sys
            print("warning: %s differs from the pinned FluidR3_GM (renders will differ)" % sf2, file=sys.stderr)
    v = calibrate(sf2)
    os.makedirs(CACHE, exist_ok=True)
    with open(path + ".%d.tmp" % os.getpid(), "w") as f:
        json.dump({"tag": tag, "samples": v}, f)
    os.replace(path + ".%d.tmp" % os.getpid(), path)
    return v


def calibrate(sf2: str = SF2_GM) -> int:
    from seq import Note
    grid = Grid(120.0)
    rng = np.random.default_rng(7)
    starts = [k * 1.25 + float(rng.uniform(0, 0.25)) for k in range(24)]
    part = Part(Note(float(b), 0.1, 37, 1.0) for b in starts)
    y = render_midi(build_midi(part, grid, 32.0, channel=9, tail_beats=2), sf2).mean(axis=0)
    beat_n = grid.beat_s * SR
    pre = int(round(PREROLL_S * SR))
    offs = []
    for b in starts:
        s = pre + int(round(b * beat_n))
        seg = np.abs(y[s - 2000:s + 3000])
        i = int(np.argmax(seg > 0.02 * seg.max())) - 2000
        offs.append(i)
    return int(np.median(offs))


def render(part: Part, grid: Grid, n: int, *, program: int | str = 0, bank: int = 0,
           channel: int = 0, drums: bool = False, kit: int | str = 0, cc: dict | None = None,
           bend=None, bend_range: int = 2, volume: int = 127, gain: float = 1.0,
           tail_beats: float = 8.0, sf2: str = SF2_GM) -> np.ndarray:
    """Renders a Part through FluidSynth into a seamless (2, n) loop.
    program: GM number or PROGRAMS name; drums=True uses channel 10 with `kit`
    (number or KITS name) and the Part's GM drum keys (drums.pattern parts work)."""
    loop_beats = n / (grid.beat_s * SR)
    if drums:
        channel = 9
        program = KITS.get(kit, kit) if isinstance(kit, str) else kit
    elif isinstance(program, str):
        program = PROGRAMS[program]
    mid = build_midi(part, grid, loop_beats, program=int(program), bank=bank, channel=channel, cc=cc,
                     bend=bend, bend_range=bend_range, volume=volume, tail_beats=tail_beats)
    y = render_midi(mid, sf2)
    start = int(round(PREROLL_S * SR)) + latency(sf2)
    y = y[:, start:]
    if y.shape[1] < n:
        y = np.pad(y, ((0, 0), (0, n - y.shape[1])))
    return wrap(y, n) * gain
