#!/usr/bin/env python3
"""Renders a song module (tools/music/songs/<song>.py) to mastered Ogg stems.

    python3 tools/music/render.py <song> [--only drums bass] [--out DIR] [--png] [--wav]
                                         [--tres] [--no-stingers | --stingers-only] [--jobs N]

Audio goes to game/assets/music/<id>/ (<stem>.ogg, stinger_<name>.ogg); songs whose
name starts with "_" (demos, sketches) always go to build/music/<id>/ instead.
Reports always go to build/music/<id>/: report.json, overview.png (stems) and
mixes.png (one row per context) with --png. --tres then runs song_tres.py build <id>
(game/audio/music/<id>.tres: measured trims, contexts scaled to their loudness targets).
Stems render in parallel processes. Re-runs itself with ~/.venvs/chaleur-audio if
the system python lacks scipy/mido/pedalboard.
"""
from __future__ import annotations

import os
import sys

import _bootstrap  # noqa: F401  (venv re-exec + sys.path)

HERE = os.path.dirname(os.path.abspath(__file__))

import argparse  # noqa: E402
import importlib.util  # noqa: E402
import json  # noqa: E402
import time  # noqa: E402
from concurrent.futures import ProcessPoolExecutor  # noqa: E402

import numpy as np  # noqa: E402

import analysis  # noqa: E402
import master  # noqa: E402
from engine import Ctx  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(HERE))
CONTEXTS = ("menu", "lobby", "garage", "race_calm", "race_tense", "final_lap", "podium")
OPTIONAL_CONTEXTS = ("final_lap_calm",)   # derived by song_tres.py when a song omits it
# Rumble high-pass per stem name (Hz, default 25): kick/impact stems lose their
# inaudible sub-35 Hz energy. A song module may override with HIGHPASS = {stem: hz}.
HIGHPASS_HZ = {"drums_full": 32.0, "breaks": 32.0, "fx": 32.0, "sub": 32.0}
_MODS: dict = {}


def load_song(name: str):
    path = name if name.endswith(".py") else os.path.join(HERE, "songs", name + ".py")
    if path not in _MODS:
        spec = importlib.util.spec_from_file_location("song_" + os.path.basename(path)[:-3], path)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        _MODS[path] = mod
    return _MODS[path]


def validate(mod) -> list[str]:
    errs = []
    meta = getattr(mod, "META", None)
    if not isinstance(meta, dict):
        return ["META dict missing"]
    if meta.get("linear"):
        return ["linear cue (META['linear']): render it with tools/music/linear.py"]
    for k in ("id", "title_fr", "theme", "bpm", "key", "bars"):
        if k not in meta:
            errs.append("META.%s missing" % k)
    stems = getattr(mod, "STEMS", {})
    if not stems:
        errs.append("STEMS empty")
    mixes = getattr(mod, "MIXES", {})
    for c in CONTEXTS:
        if c not in mixes:
            errs.append("MIXES.%s missing" % c)
    for c in mixes:
        if c not in CONTEXTS and c not in OPTIONAL_CONTEXTS:
            errs.append("MIXES.%s is not a context" % c)
    for c, lv in mixes.items():
        for s in stems:
            v = lv.get(s)
            if v is None or not 0.0 <= float(v) <= 1.0:
                errs.append("MIXES.%s.%s must be 0..1" % (c, s))
        for s in lv:
            if s not in stems:
                errs.append("MIXES.%s names unknown stem %s" % (c, s))
    return errs


def _render_stem(song: str, stem: str, seed) -> tuple[str, np.ndarray, dict, float]:
    t0 = time.time()
    mod = load_song(song)
    ctx = Ctx(mod.META, seed)
    x = np.asarray(mod.STEMS[stem](ctx), dtype=np.float64)
    if x.shape != (2, ctx.n):
        raise ValueError("stem %s returned %s, expected (2, %d)" % (stem, x.shape, ctx.n))
    if not np.all(np.isfinite(x)):
        raise ValueError("stem %s has NaN/inf" % stem)
    target = getattr(mod, "TARGETS", {}).get(stem, master.STEM_TARGET_LUFS)
    hp_hz = {**HIGHPASS_HZ, **getattr(mod, "HIGHPASS", {})}.get(stem, 25.0)
    y, info = master.master_stem(x, target, hp_hz=hp_hz)
    return stem, y.astype(np.float32), info, time.time() - t0


def _render_stinger(song: str, name: str, seed) -> tuple[str, np.ndarray, float]:
    t0 = time.time()
    mod = load_song(song)
    ctx = Ctx(mod.META, seed)
    y = master.master_oneshot(np.asarray(mod.STINGERS[name](ctx), dtype=np.float64))
    return name, y.astype(np.float32), time.time() - t0


def fmt_row(name: str, r: dict) -> str:
    return ("%-14s %6.1f %6.1f %6.1f %5.1f %6.1f %5.1f %6.0f %5.1f %5.1f %5.1f %5.2f %6.1f %6.1f" % (
        name, r["lufs_i"], r["lufs_st_max"], r["tp_db"], r["crest_db"], r["lra"], r["onsets_per_s"],
        r["centroid_hz"], r["sub<60"], r["low<250"], r["air"], r["corr"], r.get("step_db", 0), r.get("click_db", 0)))


HEADER = ("%-14s %6s %6s %6s %5s %6s %5s %6s %5s %5s %5s %5s %6s %6s" % (
    "", "LUFS", "STmax", "TP", "crest", "LRA", "ons/s", "cent", "sub%", "low%", "air%", "corr", "seamS", "click"))


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("song")
    ap.add_argument("--only", nargs="*", help="render only these stems")
    ap.add_argument("--out", help="audio output dir (default per song id, see above)")
    ap.add_argument("--png", action="store_true", help="write overview.png and mixes.png")
    ap.add_argument("--wav", action="store_true", help="also write float WAVs next to the report")
    ap.add_argument("--tres", action="store_true", help="write game/audio/music/<id>.tres")
    ap.add_argument("--no-stingers", action="store_true")
    ap.add_argument("--stingers-only", action="store_true", help="re-render the stingers, keep the stems")
    ap.add_argument("--seed", type=int, help="override META.seed")
    ap.add_argument("--jobs", type=int, default=min(8, os.cpu_count() or 1))
    a = ap.parse_args()

    t_all = time.time()
    mod = load_song(a.song)
    errs = validate(mod)
    if errs:
        sys.exit("song invalid:\n  " + "\n  ".join(errs))
    meta = mod.META
    sid = meta["id"]
    scratch = os.path.basename(a.song).startswith("_") or sid.startswith("_")
    rel_dir = "assets/music/%s" % sid
    out = a.out or (os.path.join(ROOT, "build", "music", sid) if scratch else os.path.join(ROOT, "game", rel_dir))
    rep_dir = os.path.join(ROOT, "build", "music", sid)
    os.makedirs(out, exist_ok=True)
    os.makedirs(rep_dir, exist_ok=True)
    stems = [] if a.stingers_only else (a.only or list(mod.STEMS))
    stingers = [] if (a.no_stingers or a.only) else list(getattr(mod, "STINGERS", {}))

    rendered, infos, times = {}, {}, {}
    with ProcessPoolExecutor(max_workers=max(1, a.jobs)) as pool:
        futs = [pool.submit(_render_stem, a.song, s, a.seed) for s in stems]
        sfuts = [pool.submit(_render_stinger, a.song, s, a.seed) for s in stingers]
        for f in futs:
            s, y, info, dt = f.result()
            rendered[s], infos[s], times[s] = y.astype(np.float64), info, dt
            master.encode_ogg(y, os.path.join(out, s + ".ogg"))
            np.save(os.path.join(rep_dir, s + ".npy"), y)
            if a.wav:
                master.write_wav(y, os.path.join(rep_dir, s + ".wav"))
        stinger_audio = {}
        for f in sfuts:
            s, y, dt = f.result()
            times["stinger_" + s] = dt
            stinger_audio[s] = y
            master.encode_ogg(y, os.path.join(out, "stinger_%s.ogg" % s))
            if a.wav:
                master.write_wav(y, os.path.join(rep_dir, "stinger_%s.wav" % s))

    bpm, bpb = float(meta["bpm"]), int(meta.get("beats_per_bar", 4))
    report = {"id": sid, "out": out, "stems": {}, "mixes": {}, "stingers": {}, "seconds": {}}
    print("%s  %s  (%s, %g BPM, %d bars = %.2f s) -> %s" % (sid, meta["title_fr"], meta["key"], bpm,
                                                         meta["bars"], Ctx(meta).seconds, out))
    print(HEADER)
    for s, y in rendered.items():
        r = analysis.report(y, True, bpm, bpb)
        r.update(infos[s])
        report["stems"][s] = r
        print(fmt_row(s, r) + ("   limit %.1f dB" % infos[s]["limit_db"] if infos[s]["limit_db"] > 3 else ""))
    full = bool(rendered) and len(rendered) == len(mod.STEMS)
    if full:
        print("-- mixes (stems at MIXES levels, trim 0)")
        for c, lv in mod.MIXES.items():
            r = analysis.report(analysis.mix(rendered, lv), True, bpm, bpb)
            report["mixes"][c] = r
            print(fmt_row(c, r) + ("   PEAK OVER 0 dBFS" if r["peak_db"] > 0 else ""))
    for s, y in (stinger_audio if stingers else {}).items():
        r = analysis.report(y, False)
        report["stingers"][s] = r
        print("stinger %-10s %.2f s  max-400ms %.1f LUFS  peak %.1f dB" % (
            s, r["dur_s"], float(analysis.momentary(y, loop=False).max()), r["peak_db"]))
    if a.png:
        import png
        png.stack_png(os.path.join(rep_dir, "overview.png"), list(rendered.values()),
                      labels=list(rendered), bpm=bpm, beats_per_bar=bpb)
        if full:
            png.stack_png(os.path.join(rep_dir, "mixes.png"),
                          [analysis.mix(rendered, lv) for lv in mod.MIXES.values()],
                          labels=list(mod.MIXES), bpm=bpm, beats_per_bar=bpb)
        print("png: %s/overview.png%s" % (rep_dir, ", mixes.png" if full else ""))
    if a.tres:
        if scratch:
            print("--tres ignored for scratch songs")
        elif sid == "coop":
            sys.exit("refusing to overwrite coop.tres")
        else:
            import song_tres
            song_tres.build(sid)
            print("(register new songs in game/audio/music/library.tres, then tools/godot.sh --headless --import)")
    report["seconds"] = {k: round(v, 2) for k, v in times.items()}
    report["seconds"]["total"] = round(time.time() - t_all, 2)
    with open(os.path.join(rep_dir, "report.json"), "w") as f:
        json.dump(report, f, indent=1)
    print("time: total %.1f s; per stem %s" % (time.time() - t_all,
          ", ".join("%s %.1f" % kv for kv in times.items())))


if __name__ == "__main__":
    main()
