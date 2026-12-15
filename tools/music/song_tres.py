#!/usr/bin/env python3
"""Integrates rendered songs into the game (never plays anything).

    python3 tools/music/song_tres.py build <id> [<id> ...]  # song module -> game/audio/music/<id>.tres
    python3 tools/music/song_tres.py fit <id> [<id> ...]    # hand-written .tres (coop): rescale its mixes
    python3 tools/music/song_tres.py loudness               # every library song -> loudness.json
    python3 tools/music/song_tres.py report [--png DIR]     # metrics table (+ race_calm/race_tense PNGs)

build: reads the song module (tools/music/songs/<id>.py: META, STEMS, MIXES,
MIX_TRANSITIONS, STINGERS) and the rendered Oggs in game/assets/music/<id>/, measures
each stem's trim_db with `tools/sfx/measure_stems.py --stereo` (the BS.1770 meter the
render masters with, so trims stay near 0) and writes the DynamicMusicSong resource.

Context loudness: the module's MIXES give the balance inside each context; every
context is then scaled as a whole (all its levels times one factor, capped at 1.0) so
its integrated loudness at levels x trims lands on CONTEXT_TARGETS. Every song thus
plays each context at the same loudness, and race_tense sits 6.2 dB over race_calm.
`fit` does the same on a hand-written resource (coop.tres keeps its own mono-meter trims).

final_lap_calm (final-lap decisions): taken from MIXES when the module writes it (the
four songs do), else derived: bed stems 35 % of the way from race_calm to final_lap,
busy stems (drums_full, lead, brass...) capped at BUSY_CAP.

loudness: parses every game/audio/music/*.tres listed in library.tres, decodes the Oggs
and writes game/audio/music/loudness.json (per context: LUFS, true peak, levels used;
per stem: trims), which the GUT suite checks against the .tres and the targets.
"""
from __future__ import annotations

import os

import _bootstrap  # noqa: F401  (venv re-exec + sys.path)

import json  # noqa: E402
import re  # noqa: E402
import subprocess  # noqa: E402
import sys  # noqa: E402

import numpy as np  # noqa: E402

import analysis  # noqa: E402
from master import decode  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
MUSIC_RES = os.path.join(ROOT, "game", "audio", "music")
ASSETS = os.path.join(ROOT, "game", "assets", "music")
MEASURE = os.path.join(ROOT, "tools", "sfx", "measure_stems.py")
CONTEXT_ORDER = ["menu", "lobby", "garage", "race_calm", "race_tense", "final_lap", "final_lap_calm", "podium"]
# Integrated loudness (LUFS-like, analysis.integrated) of each context at levels x trims,
# before the Music bus (-4 dB, then a -1 dB hard limiter). Same on every song.
CONTEXT_TARGETS = {"menu": -16.0, "lobby": -18.5, "garage": -17.0, "race_calm": -21.0,
                   "final_lap_calm": -19.0, "race_tense": -14.8, "final_lap": -14.0, "podium": -15.5}
FINAL_CALM_SHARE = 0.35
BUSY_STEMS = ("drums_full", "breaks", "lead", "brass", "riff", "stabs", "sirene", "fx")
BUSY_CAP = 0.15


# ---------------------------------------------------------------- measuring

def measure_trims(paths: list[str]) -> dict[str, float]:
    """stem file basename -> trim_db, from tools/sfx/measure_stems.py --stereo."""
    out = subprocess.run([sys.executable, MEASURE, "--stereo", *paths], capture_output=True, text=True,
                         check=True, cwd=os.path.dirname(MEASURE)).stdout
    trims = {}
    for line in out.splitlines():
        m = re.match(r"(\S+)\s+.*trim_db = (-?[\d.]+)", line)
        if m:
            trims[m.group(1)] = round(float(m.group(2)), 1) + 0.0  # no "-0.0"
    return trims


def load_audio(files: dict[str, str]) -> dict[str, np.ndarray]:
    """stem -> (2, n) float, all cut to the shortest (Vorbis may pad a few samples)."""
    audio = {s: decode(f) for s, f in files.items()}
    n = min(x.shape[1] for x in audio.values())
    return {s: x[:, :n] for s, x in audio.items()}


def fit_levels(audio: dict, trims: dict, levels: dict, target: float) -> dict:
    """levels x g (each capped at 1.0) so the mix's integrated loudness hits target."""
    if not any(levels.values()):
        return dict(levels)
    g, err = 1.0, 0.0
    out = dict(levels)
    for _ in range(8):
        out = {s: min(1.0, round(v * g, 3)) for s, v in levels.items()}
        err = target - analysis.integrated(analysis.mix(audio, out, trims))
        if abs(err) < 0.03:
            break
        g *= 10 ** (err / 20)
    if abs(err) >= 0.1:
        print("  warning: context reaches only %.1f LUFS (target %.1f): levels capped" % (target - err, target))
    return out


def derived_final_calm(mixes: dict) -> dict:
    calm, final = mixes["race_calm"], mixes["final_lap"]
    out = {}
    for s in calm:
        v = calm[s] + FINAL_CALM_SHARE * (final[s] - calm[s])
        out[s] = round(min(v, BUSY_CAP) if s in BUSY_STEMS else v, 2)
    return out


def fit_mixes(audio: dict, trims: dict, mixes: dict) -> dict:
    return {c: fit_levels(audio, trims, mixes[c], CONTEXT_TARGETS[c]) for c in CONTEXT_ORDER if c in mixes}


# ---------------------------------------------------------------- .tres I/O

def write_tres(path: str, sid: str, stems: list[str], files: dict, trims: dict, mixes: dict,
               stingers: dict, transitions: dict, default_context: str, transition_s: float,
               bpm: float, beats_per_bar: int) -> None:
    lines = ['[gd_resource type="Resource" script_class="DynamicMusicSong" format=3]', "",
             '[ext_resource type="Script" path="res://audio/dynamic_music_song.gd" id="1_song"]',
             '[ext_resource type="Script" path="res://audio/dynamic_music_stem.gd" id="2_stem"]',
             '[ext_resource type="Script" path="res://audio/dynamic_music_mix.gd" id="3_mix"]']
    for i, s in enumerate(stems):
        lines.append('[ext_resource type="AudioStream" path="%s" id="s%d_%s"]' % (files[s], i, s))
    for i, (name, file) in enumerate(stingers.items()):
        lines.append('[ext_resource type="AudioStream" path="%s" id="t%d_%s"]' % (file, i, name))
    for i, s in enumerate(stems):
        lines += ["", '[sub_resource type="Resource" id="Stem_%s"]' % s, 'script = ExtResource("2_stem")',
                  'id = &"%s"' % s, 'stream = ExtResource("s%d_%s")' % (i, s), "trim_db = %s" % trims[s]]
    for c, lv in mixes.items():
        levels = ", ".join('&"%s": %s' % (s, float(lv[s])) for s in stems)
        lines += ["", '[sub_resource type="Resource" id="Mix_%s"]' % c, 'script = ExtResource("3_mix")',
                  'context = &"%s"' % c, "levels = {%s}" % levels]
        if c in transitions:
            lines.append("transition_seconds = %s" % float(transitions[c]))
    stinger_dict = ", ".join('&"%s": ExtResource("t%d_%s")' % (n, i, n) for i, n in enumerate(stingers))
    lines += ["", "[resource]", 'script = ExtResource("1_song")', 'id = &"%s"' % sid,
              'default_context = &"%s"' % default_context,
              "default_transition_seconds = %s" % float(transition_s),
              "bpm = %s" % float(bpm), "beats_per_bar = %d" % int(beats_per_bar),
              'stems = Array[ExtResource("2_stem")]([%s])' % ", ".join('SubResource("Stem_%s")' % s for s in stems),
              'mixes = Array[ExtResource("3_mix")]([%s])' % ", ".join('SubResource("Mix_%s")' % c for c in mixes),
              "stingers = Dictionary[StringName, AudioStream]({%s})" % stinger_dict, ""]
    with open(path, "w") as f:
        f.write("\n".join(lines))


def parse_tres(path: str) -> dict:
    """{id, bpm, stems: {stem: (file, trim)}, mixes: {ctx: {stem: level}}} from a DynamicMusicSong .tres."""
    text = open(path).read()
    ext = dict(re.findall(r'\[ext_resource type="AudioStream" path="res://([^"]+)" id="([^"]+)"\]', text))
    ext = {v: k for k, v in ext.items()}
    stems, mixes = {}, {}
    for block in text.split("\n\n"):
        sid = re.search(r'^id = &"([^"]+)"', block, re.M)
        stream = re.search(r'^stream = ExtResource\("([^"]+)"\)', block, re.M)
        if sid and stream and "Stem_" in block:
            trim = re.search(r"^trim_db = (-?[\d.]+)", block, re.M)
            stems[sid.group(1)] = (ext[stream.group(1)], float(trim.group(1)) if trim else 0.0)
        ctx = re.search(r'^context = &"([^"]+)"', block, re.M)
        if ctx:
            lv = re.search(r"^levels = \{(.*)\}", block, re.M).group(1)
            mixes[ctx.group(1)] = {k: float(v) for k, v in re.findall(r'&"([^"]+)": ([\d.]+)', lv)}
    song_id = re.search(r'\[resource\][^\[]*?^id = &"([^"]+)"', text, re.M | re.S).group(1)
    bpm = float(re.search(r"^bpm = ([\d.]+)", text, re.M).group(1))
    return {"id": song_id, "bpm": bpm, "stems": stems, "mixes": mixes}


def library_songs() -> list[dict]:
    """Songs listed in game/audio/music/library.tres (paths), in library order."""
    lib = open(os.path.join(MUSIC_RES, "library.tres")).read()
    return [parse_tres(os.path.join(MUSIC_RES, res)) for res in re.findall(r'"res://audio/music/([^"]+\.tres)"', lib)]


def song_audio(song: dict) -> tuple[dict, dict]:
    audio = load_audio({s: os.path.join(ROOT, "game", f) for s, (f, _t) in song["stems"].items()})
    return audio, {s: t for s, (_f, t) in song["stems"].items()}


# ---------------------------------------------------------------- commands

def build(sid: str) -> None:
    import render
    mod = render.load_song(sid)
    meta = mod.META
    stems = list(mod.STEMS)
    folder = os.path.join(ASSETS, sid)
    paths = {s: os.path.join(folder, s + ".ogg") for s in stems}
    measured = measure_trims(list(paths.values()))
    trims = {s: measured[s + ".ogg"] for s in stems}
    mixes = {c: {s: float(lv[s]) for s in stems} for c, lv in mod.MIXES.items()}
    if "final_lap_calm" not in mixes:
        mixes["final_lap_calm"] = derived_final_calm(mixes)
    print("%s: trims %s" % (sid, trims))
    mixes = fit_mixes(load_audio(paths), trims, mixes)
    rel = "res://assets/music/%s/" % sid
    write_tres(os.path.join(MUSIC_RES, sid + ".tres"), sid, stems, {s: rel + s + ".ogg" for s in stems}, trims,
               mixes, {n: rel + "stinger_%s.ogg" % n for n in getattr(mod, "STINGERS", {})},
               getattr(mod, "MIX_TRANSITIONS", {}), meta.get("default_context", "menu"),
               meta.get("transition_s", 1.0), meta["bpm"], meta.get("beats_per_bar", 4))


def fit(sid: str) -> None:
    """Rescales the mixes of a hand-written resource in place (levels lines only)."""
    path = os.path.join(MUSIC_RES, sid + ".tres")
    song = parse_tres(path)
    audio, trims = song_audio(song)
    mixes = fit_mixes(audio, trims, song["mixes"])
    text = open(path).read()
    for c, lv in mixes.items():
        pattern = r'(context = &"%s"\nlevels = \{)[^}]*(\})' % c
        body = ", ".join('&"%s": %s' % (s, float(lv[s])) for s in song["mixes"][c])
        text, n = re.subn(pattern, lambda m: m.group(1) + body + m.group(2), text)
        assert n == 1, (sid, c)
    with open(path, "w") as f:
        f.write(text)
    print("%s: fitted %s" % (path, ", ".join(mixes)))


def loudness() -> None:
    out = {}
    for song in library_songs():
        audio, trims = song_audio(song)
        ctxs = {}
        for c, lv in song["mixes"].items():
            y = analysis.mix(audio, lv, trims)
            ctxs[c] = {"lufs": round(analysis.integrated(y), 2), "tp_db": round(analysis.true_peak_db(y), 2),
                       "levels": lv}
        out[song["id"]] = {"trims": trims, "contexts": ctxs}
        print("%-18s %s" % (song["id"], "  ".join("%s %.1f" % (c, v["lufs"]) for c, v in ctxs.items())))
    with open(os.path.join(MUSIC_RES, "loudness.json"), "w") as f:
        json.dump(out, f, indent=1, sort_keys=True)
        f.write("\n")


def report(png_dir: str | None) -> None:
    """Markdown metrics table: per song x context loudness, onsets, centroid, peak."""
    print("| Song | Context | LUFS-I | ST median | ST max | dBTP | onsets/s | centroid Hz |")
    print("|---|---|---|---|---|---|---|---|")
    for song in library_songs():
        audio, trims = song_audio(song)
        for c in CONTEXT_ORDER:
            y = analysis.mix(audio, song["mixes"][c], trims)
            st = analysis.short_term(y)
            print("| %s | %s | %.1f | %.1f | %.1f | %.1f | %.2f | %.0f |" % (
                song["id"], c, analysis.integrated(y), float(np.median(st)), float(st.max()),
                analysis.true_peak_db(y), len(analysis.onsets(y)) / (y.shape[1] / 44100.0),
                analysis.spectrum_stats(y)["centroid_hz"]))
            if png_dir and c in ("race_calm", "race_tense"):
                import png
                os.makedirs(png_dir, exist_ok=True)
                png.spectrogram_png(os.path.join(png_dir, "%s_%s.png" % (song["id"], c)), y, bpm=song["bpm"],
                                    label="%s  %s" % (song["id"], c))


def main() -> None:
    args = sys.argv[1:]
    if len(args) >= 2 and args[0] == "build":
        for sid in args[1:]:
            build(sid)
    elif len(args) >= 2 and args[0] == "fit":
        for sid in args[1:]:
            fit(sid)
    elif args == ["loudness"]:
        loudness()
    elif args[:1] == ["report"]:
        report(args[2] if len(args) >= 3 and args[1] == "--png" else None)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
