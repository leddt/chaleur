#!/usr/bin/env python3
"""Renders a LINEAR song module (a cue with a start and an end, e.g. the trailer) to
mastered WAVs. Loop songs keep using render.py; this path never wraps anything.

    python3 tools/music/linear.py <song> [--png] [--only stem ...] [--out DIR] [--sr 48000]

Song module protocol (on top of META / STEMS of a loop song, see README.md):
    META["linear"] = True, META["tail_bars"] (render margin after the last bar, cut off)
    LEVELS   {stem: dB}       mix level of each stem after it is normalized to -18 LUFS
    HITS     ("hits", ...)    stems exported separately as <id>_hits.wav (SFX-like layer)
    GAPS     [(beat0, beat1)] hard silences applied to every stem (e.g. a stop before a drop)
    ARC      [(beat, dB)]     optional mix automation on everything (the loudness arc), linear in dB
    FADE_OUT (beat0, seconds) fade from beat0 to digital silence at `seconds`
    TARGET_LUFS / CEILING_DBTP  master loudness (integrated) and true-peak ceiling
    CUES     [{"bar", "beat", "kind", "event"}] written as a cue sheet (bar.beat -> seconds)
    OUT_DIR / CUE_SHEET       repo-relative output folder and cue-sheet path
Stems are rendered in parallel with a LinearCtx: same API as engine.Ctx, but ctx.n
covers bars + tail_bars, ctx.fx runs the effect once (no loop seam), nothing wraps.
Outputs: <id>_cue.wav (full mix), <id>_hits.wav and <id>_bed.wav with cue = bed + hits
exactly (one shared limiter gain curve), 24-bit PCM at --sr; report.json, bars.txt
(short-term LUFS per bar) and spectrogram PNGs in build/music/<id>/.
"""
from __future__ import annotations

import os
import sys

import _bootstrap  # noqa: F401  (venv re-exec + sys.path)

HERE = os.path.dirname(os.path.abspath(__file__))

import argparse  # noqa: E402
import json  # noqa: E402
import subprocess  # noqa: E402
import time  # noqa: E402
from concurrent.futures import ProcessPoolExecutor  # noqa: E402

import numpy as np  # noqa: E402
from scipy.ndimage import minimum_filter1d, uniform_filter1d  # noqa: E402
from scipy.signal import resample_poly  # noqa: E402

import analysis  # noqa: E402
import fx  # noqa: E402
from engine import Ctx  # noqa: E402
from recur import SR  # noqa: E402
from render import load_song  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(HERE))


class LinearCtx(Ctx):
    """Ctx for one-way cues: the buffer holds bars + tail_bars, effects run once."""

    def __init__(self, meta: dict, seed: int | None = None):
        m = dict(meta)
        self.body_bars = int(meta["bars"])
        m["bars"] = self.body_bars + int(meta.get("tail_bars", 2))
        super().__init__(m, seed)
        self.body_n = self.grid.smp(self.grid.bars(self.body_bars))

    def fx(self, x, fn):
        return np.ascontiguousarray(fn(x))


def _render(song: str, stem: str):
    t0 = time.time()
    mod = load_song(song)
    ctx = LinearCtx(mod.META)
    x = np.asarray(mod.STEMS[stem](ctx), dtype=np.float64)
    if x.shape != (2, ctx.n) or not np.all(np.isfinite(x)):
        raise ValueError("stem %s: bad shape %s or NaN" % (stem, x.shape))
    return stem, x.astype(np.float32), time.time() - t0


def _gate_curve(ctx: LinearCtx, gaps, fade_out, end_s: float) -> np.ndarray:
    g = np.ones(ctx.n)
    f = int(0.002 * SR)
    for b0, b1 in gaps:
        i0, i1 = ctx.smp(b0), ctx.smp(b1)
        g[i0:i1] = 0.0
        g[i0 - f:i0] *= np.linspace(1, 0, f)
    if fade_out:
        i0, i1 = ctx.smp(fade_out[0]), int(fade_out[1] * SR)
        g[i0:i1] *= np.linspace(1, 0, i1 - i0) ** 2
        g[i1:] = 0.0
    g[int(end_s * SR):] = 0.0
    return g


def _arc_curve(ctx: LinearCtx, arc) -> np.ndarray:
    if not arc:
        return np.ones(ctx.n)
    from seq import Curve
    return 10 ** (ctx.curve(Curve([(b, float(d)) for b, d in arc], "lin")) / 20)


def _tp_env(x: np.ndarray) -> np.ndarray:
    """Per-sample 4x-oversampled absolute peak over both channels."""
    up = np.abs(resample_poly(x, 4, 1, axis=1)).max(axis=0)
    return up[:x.shape[1] * 4].reshape(-1, 4).max(axis=1)


def limiter_gain(x: np.ndarray, ceiling_db: float, ms: float = 12.0) -> np.ndarray:
    """Zero-latency offline limiter gain (n,): never above what keeps |x| (true peak)
    under the ceiling; min-filter then box-smooth so it moves over ~ms."""
    need = np.minimum(1.0, fx.db(ceiling_db) / np.maximum(_tp_env(x), 1e-9))
    L = max(3, int(ms * SR / 1000))
    return uniform_filter1d(minimum_filter1d(need, 2 * L + 1), L)


def master(bed: np.ndarray, hits: np.ndarray, target: float, ceiling: float):
    """Same gain + limiter curve on bed and hits; returns (bed, hits, gain_db, gain-reduction dB (n,))."""
    gain = target - analysis.integrated(bed + hits, loop=False)
    for _ in range(6):
        g = limiter_gain((bed + hits) * fx.db(gain), ceiling) * fx.db(gain)
        err = target - analysis.integrated((bed + hits) * g, loop=False)
        gain += err
        if abs(err) < 0.03:
            break
    g = limiter_gain((bed + hits) * fx.db(gain), ceiling) * fx.db(gain)
    return bed * g, hits * g, gain, -20 * np.log10(g / fx.db(gain))


def write_wav24(x: np.ndarray, path: str, sr: int) -> None:
    y = x if sr == SR else resample_poly(x, sr // np.gcd(sr, SR), SR // np.gcd(sr, SR), axis=1)
    data = np.ascontiguousarray(np.clip(y, -1, 1).T.astype("<f4")).tobytes()
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR if sr == SR else sr), "-ac", "2",
                    "-i", "pipe:0", "-map_metadata", "-1", "-fflags", "+bitexact", "-c:a", "pcm_s24le", path],
                   input=data, check=True)


def cue_sheet(mod, ctx: LinearCtx) -> dict:
    meta = mod.META
    bar_s = ctx.grid.bar_s
    rows = []
    for c in mod.CUES:
        t = (c["bar"] - 1) * bar_s + (c.get("beat", 1) - 1) * ctx.grid.beat_s
        rows.append({"bar": c["bar"], "beat": c.get("beat", 1), "time_s": round(t, 6),
                     "frame_60fps": int(round(t * 60)), "kind": c["kind"], "event": c["event"]})
    return {"song": meta["id"], "bpm": meta["bpm"], "beats_per_bar": ctx.grid.beats_per_bar,
            "beat_s": round(ctx.grid.beat_s, 6), "bar_s": round(bar_s, 6), "bars": ctx.body_bars,
            "duration_s": round(ctx.body_n / SR, 6),
            "files": {k: os.path.join(mod.OUT_DIR, "%s_%s.wav" % (meta["id"], k)) for k in ("cue", "bed", "hits")},
            "formula": "time_s = (bar - 1) * bar_s + (beat - 1) * beat_s; frame = (bar-1)*100 + (beat-1)*25",
            "cues": rows}


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("song")
    ap.add_argument("--only", nargs="*", help="render only these stems (quick listen-free checks)")
    ap.add_argument("--out", help="audio dir (default: the module's OUT_DIR)")
    ap.add_argument("--sr", type=int, default=48000)
    ap.add_argument("--png", action="store_true")
    ap.add_argument("--jobs", type=int, default=min(8, os.cpu_count() or 1))
    a = ap.parse_args()

    mod = load_song(a.song)
    meta = mod.META
    if not meta.get("linear"):
        sys.exit("%s is not a linear song (META['linear'] missing): use render.py" % a.song)
    sid = meta["id"]
    ctx = LinearCtx(meta)
    out = a.out or os.path.join(ROOT, mod.OUT_DIR)
    rep = os.path.join(ROOT, "build", "music", sid)
    os.makedirs(out, exist_ok=True)
    os.makedirs(rep, exist_ok=True)
    names = a.only or list(mod.STEMS)
    t_all = time.time()
    raw = {}
    with ProcessPoolExecutor(max_workers=max(1, a.jobs)) as pool:
        for s, x, dt in pool.map(_render, [a.song] * len(names), names):
            raw[s] = x.astype(np.float64)
            print("stem %-10s %5.1f s" % (s, dt))
    end_s = ctx.body_n / SR
    gate = _gate_curve(ctx, getattr(mod, "GAPS", ()), getattr(mod, "FADE_OUT", None), end_s)
    gate = gate * _arc_curve(ctx, getattr(mod, "ARC", None))
    bed, hits = np.zeros((2, ctx.n)), np.zeros((2, ctx.n))
    levels = {}
    for s, x in raw.items():
        x = fx.hp(x, 28.0, 0.6)
        lu = analysis.integrated(x, loop=False)
        x = x * fx.db(-18.0 - lu + mod.LEVELS.get(s, 0.0)) * gate
        levels[s] = round(lu, 2)
        np.save(os.path.join(rep, s + ".npy"), x[:, :ctx.body_n].astype(np.float32))
        if s in mod.HITS:
            hits += x
        else:
            bed += x
    bed_m, hits_m, gain, gr = master(bed, hits, mod.TARGET_LUFS, mod.CEILING_DBTP)
    bed_m, hits_m = bed_m[:, :ctx.body_n], hits_m[:, :ctx.body_n]
    cue = bed_m + hits_m
    for k, x in (("cue", cue), ("bed", bed_m), ("hits", hits_m)):
        write_wav24(x, os.path.join(out, "%s_%s.wav" % (sid, k)), a.sr)
    sheet = cue_sheet(mod, ctx)
    with open(os.path.join(ROOT, mod.CUE_SHEET), "w") as f:
        json.dump(sheet, f, indent=1, ensure_ascii=False)
        f.write("\n")
    # ---- analysis
    bar_n = ctx.smp(ctx.grid.beats_per_bar)
    st = analysis.short_term(cue, loop=False, hop=0.05)
    lines = ["bar  time_s  ST_LUFS(end of bar, 3 s)  M_max  GR_max  event"]
    mom = analysis.momentary(cue, loop=False, hop=0.05)
    ev = {c["bar"]: c["kind"] for c in sheet["cues"]}
    for b in range(ctx.body_bars):
        t1 = (b + 1) * bar_n / SR
        i = min(len(st) - 1, max(0, int((t1 - 3.0) / 0.05)))
        m0, m1 = int(b * bar_n / SR / 0.05), int((t1 - 0.4) / 0.05) + 1
        lines.append("%3d %7.2f %7.1f %24.1f %7.1f  %s" % (b + 1, b * bar_n / SR, st[i], mom[m0:max(m1, m0 + 1)].max(),
                                                           gr[b * bar_n:(b + 1) * bar_n].max(), ev.get(b + 1, "")))
    report = {"id": sid, "duration_s": cue.shape[1] / SR, "lufs_i": analysis.integrated(cue, loop=False),
              "true_peak_dbtp": analysis.true_peak_db(cue), "master_gain_db": gain, "max_gain_reduction_db": float(gr.max()),
              "hits_lufs_i": analysis.integrated(hits_m, loop=False), "stem_raw_lufs": levels,
              "last_200ms_peak": float(np.abs(cue[:, -int(0.2 * SR):]).max())}
    with open(os.path.join(rep, "report.json"), "w") as f:
        json.dump(report, f, indent=1)
    with open(os.path.join(rep, "bars.txt"), "w") as f:
        f.write("\n".join(lines) + "\n")
    print("\n".join(lines))
    print(json.dumps(report, indent=1))
    if a.png:
        import png
        png.spectrogram_png(os.path.join(rep, "cue.png"), cue, bpm=meta["bpm"], label="%s cue" % sid,
                            width=1920, height=360)
        png.stack_png(os.path.join(rep, "stems.png"), [raw[s][:, :ctx.body_n] for s in raw] + [hits_m],
                      labels=list(raw) + ["hits (mastered)"], bpm=meta["bpm"], width=1920, height=160)
        print("png: %s/cue.png, stems.png" % rep)
    print("done in %.1f s -> %s" % (time.time() - t_all, out))


if __name__ == "__main__":
    main()
