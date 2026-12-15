"""Checks and sheets for the trailer edit (called by edit.py; `edit.py --check` alone).

Prints: streams, the cut table (planned frame vs the measured scene change, cue sheet
event on that frame), frozen / black runs, loudness. Writes contact_sheet.png (one frame
per shot), contact_seconds.png (one frame per second), edit/cuts_N.png (the frame before
and after every cut) and edit/report.json. LOOK at the PNGs.
"""
from __future__ import annotations

import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FPS = 60
FONT = ROOT / "game/assets/fonts/BarlowCondensed-Medium.ttf"


def _run(cmd: list[str]) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, check=True, capture_output=True, text=True)


def frame_count(p: Path) -> int:
    r = _run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-count_packets",
              "-show_entries", "stream=nb_read_packets", "-of", "csv=p=0", str(p)])
    return int(r.stdout.strip().rstrip(","))


def bar_beat(frame: int) -> str:
    return f"{frame // 100 + 1}.{(frame % 100) // 25 + 1}" + ("" if frame % 25 == 0 else "+")


def probe(out: Path) -> dict:
    r = _run(["ffprobe", "-v", "error", "-show_entries",
              "format=duration,bit_rate:stream=codec_name,profile,width,height,r_frame_rate,"
              "pix_fmt,sample_rate,channels,bit_rate", "-of", "json", str(out)])
    return json.loads(r.stdout)


def frame_stats(out: Path, work: Path) -> list[dict]:
    """Per frame: scene score (scdet), YDIF (frozen), YAVG (black). Downscaled for speed."""
    meta = work / "frame_stats.txt"
    _run(["ffmpeg", "-v", "error", "-y", "-i", str(out), "-an", "-vf",
          f"scale=480:270,scdet=t=100,signalstats,metadata=print:file={meta}", "-f", "null", "-"])
    rows: list[dict] = []
    for line in meta.read_text().splitlines():
        if line.startswith("frame:"):
            rows.append({"n": int(line.split()[0][6:])})
        elif "=" in line and rows:
            k, v = line.split("=", 1)
            key = {"lavfi.scd.score": "scd", "lavfi.signalstats.YDIF": "ydif",
                   "lavfi.signalstats.YAVG": "yavg"}.get(k)
            if key:
                rows[-1][key] = float(v)
    return rows


def runs(rows: list[dict], pred, min_len: int) -> list[tuple[int, int]]:
    found, start = [], None
    for r in rows + [{"n": len(rows)}]:
        if r.get("ydif") is not None and pred(r):
            start = r["n"] if start is None else start
        else:
            if start is not None and r["n"] - start >= min_len:
                found.append((start, r["n"] - 1))
            start = None
    return found


def cut_table(shots: list[dict], rows: list[dict]) -> list[dict]:
    cues = json.loads((ROOT / "tools/trailer/cue_sheet.json").read_text())["cues"]
    by_frame = {c["frame_60fps"]: c for c in cues}
    table = []
    for prev, s in zip(shots, shots[1:]):
        f = s["start"]
        win = [r for r in rows if f - 3 <= r["n"] <= f + 3]
        best = max(win, key=lambda r: r.get("scd", 0.0))
        cue = by_frame.get(f)
        table.append({"prev": prev["id"], "shot": s["id"], "frame": f, "time_s": round(f / FPS, 3), "bar": bar_beat(f),
                      "measured": best["n"], "score": round(best.get("scd", 0.0), 1),
                      "transition": s["transition"], "cue": cue["kind"] if cue else ""})
    return table


def extract(out: Path, frames: list[int], folder: Path, prefix: str, width: int) -> list[Path]:
    folder.mkdir(parents=True, exist_ok=True)
    for p in folder.glob(f"{prefix}_*.png"):
        p.unlink()
    sel = "+".join(f"eq(n\\,{n})" for n in sorted(set(frames)))
    _run(["ffmpeg", "-v", "error", "-y", "-i", str(out), "-an", "-vf",
          f"select='{sel}',scale={width}:-2", "-fps_mode", "passthrough",
          str(folder / f"{prefix}_%03d.png")])
    files = sorted(folder.glob(f"{prefix}_*.png"))
    by_n = dict(zip(sorted(set(frames)), files))
    return [by_n[n] for n in frames]


def montage(files: list[Path], labels: list[str], cols: int, out: Path, title: str) -> None:
    args = ["montage", "-font", str(FONT), "-pointsize", "20", "-fill", "white",
            "-background", "#202329"]
    for f, label in zip(files, labels):
        args += ["-label", label, str(f)]
    args += ["-tile", f"{cols}x", "-geometry", "+4+4", "-title", title, str(out)]
    _run(["magick", *args])


def loudness(out: Path) -> dict:
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(out), "-vn",
                        "-af", "ebur128=peak=true", "-f", "null", "-"],
                       capture_output=True, text=True)
    tail = r.stderr[r.stderr.rfind("Summary:"):]
    get = lambda pat: float(re.search(pat, tail, re.S).group(1))  # noqa: E731
    return {"integrated_lufs": get(r"I:\s+(-?[\d.]+) LUFS"), "lra_lu": get(r"LRA:\s+([\d.]+) LU"),
            "true_peak_dbtp": get(r"True peak:.*?Peak:\s+(-?[\d.]+) dBFS")}


def run(out: Path, shots: list[dict], work: Path, trailer: Path) -> None:
    info = probe(out)
    total = sum(s["frames"] for s in shots)
    n = frame_count(out)
    print(f"\n{out}  duration {float(info['format']['duration']):.3f} s, {n} frames "
          f"(planned {total})")
    for st in info["streams"]:
        print("  ", {k: v for k, v in st.items() if k != "index"})
    rows = frame_stats(out, work)
    table = cut_table(shots, rows)
    print(f"\n{'shot':22} {'bar.b':>6} {'time s':>8} {'frame':>6} {'meas.':>6} {'scd':>5}  "
          f"transition   cue")
    for t in table:
        ok = "" if t["measured"] == t["frame"] else "  <-- off"
        print(f"{t['shot']:22} {t['bar']:>6} {t['time_s']:8.3f} {t['frame']:6d} "
              f"{t['measured']:6d} {t['score']:5.1f}  {t['transition'] or '':12} {t['cue']}{ok}")
    frozen = runs(rows, lambda r: r["ydif"] < 0.02, 10)
    black = runs(rows, lambda r: r["yavg"] < 20, 3)
    print(f"\nfrozen runs (>= 10 frames identical): {[(a / FPS, b / FPS) for a, b in frozen]}")
    print(f"black runs (YAVG < 20): {[(round(a / FPS, 3), round(b / FPS, 3)) for a, b in black]}")
    loud = loudness(out)
    print(f"loudness: {loud}")
    # Frames around every cut: the last frame of the outgoing shot, the first of the next.
    cut_frames = [f for t in table for f in (t["frame"] - 1, t["frame"])]
    files = extract(out, cut_frames, work / "cuts", "c", 480)
    labels = [f"{t['prev' if i == 0 else 'shot'][:3]} {'out' if i == 0 else 'in'} f{t['frame'] - 1 + i}"
              for t in table for i in (0, 1)]
    sheets = []
    for k in range(0, len(files), 14):
        p = work / f"cuts_{k // 14 + 1}.png"
        montage(files[k:k + 14], labels[k:k + 14], 4, p, "before | after each cut")
        sheets.append(str(p))
    mids = [s["start"] + min(s["frames"] - 1, (s.get("key_beat", 0) or s["frames"] * 3 // 5))
            for s in shots]
    files = extract(out, mids, work / "sheet", "s", 480)
    montage(files, [f"{s['id']}  {m / FPS:.2f} s" for s, m in zip(shots, mids)], 4,
            trailer / "contact_sheet.png", "Chaleur trailer, one frame per shot")
    secs = [int((k + 0.5) * FPS) for k in range(int(total / FPS))]
    files = extract(out, secs, work / "secs", "t", 320)
    montage(files, [f"{(m / FPS):.1f} s" for m in secs], 10, trailer / "contact_seconds.png",
            "one frame per second")
    report = {"file": str(out), "frames": n, "probe": info, "cuts": table, "frozen": frozen,
              "black": black, "loudness": loud, "cut_sheets": sheets}
    (work / "report.json").write_text(json.dumps(report, indent=1, ensure_ascii=False))
    print(f"sheets: {trailer / 'contact_sheet.png'}, {trailer / 'contact_seconds.png'}, {sheets}")
