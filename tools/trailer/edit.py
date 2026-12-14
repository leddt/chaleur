#!/usr/bin/env python3
"""Assembles the trailer from the captured shots and the music cue (ffmpeg only).

    ~/.venvs/chaleur-audio/bin/python tools/trailer/edit.py            # full edit + checks
    ~/.venvs/chaleur-audio/bin/python tools/trailer/edit.py --fast     # quick draft (ultrafast, no 720p)
    ~/.venvs/chaleur-audio/bin/python tools/trailer/edit.py --check    # checks only (existing mp4)

Inputs: build/trailer/shots/<id>/<id>.mkv (tools/trailer/capture.sh), build/trailer/music/
trailer_{bed,hits}.wav (tools/music/linear.py trailer), storyboard.json (cut grid).
Outputs: build/trailer/chaleur_trailer.mp4, chaleur_trailer_720p.mp4, contact_sheet.png,
contact_seconds.png, edit/ (captions, cut frames, report.json). See README.md "Edit".

Every shot starts on its storyboard frame (frame = (bar-1)*100 + (beat-1)*25 at 60 fps)
and lasts exactly its storyboard frame count; EDL below says which source frame is b1.
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import edit_captions  # noqa: E402
import edit_check  # noqa: E402
import edit_motion as M  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
TRAILER = ROOT / "build" / "trailer"
SHOTS = TRAILER / "shots"
WORK = TRAILER / "edit"
FPS = 60
W, H = 1920, 1080

# Edit decision list: source frame placed on the shot's first frame (b1), caption beat
# override, caption at the "top" (HUD shots: the cockpit fills the bottom), optional
# game-SFX layer (dB, under the music). Times are in the shot reports.
EDL: dict[str, dict] = {
    "S01_grille": {"in": 60, "cap_beat": 3,         # caption after the 2-beat fade-in
                   "zoom": M.punch(100, 1.05, cy=0.55, decay=30)},  # « Départ ! » on b5
    "S02_plan_secret": {"in": 60, "sfx_db": -6.0, "cap_pos": "top"},  # lever + clicks
    "S03_premiere_carte": {"in": 130, "sfx_db": -6.0, "cap_pos": "top", "cap_beat": 1},  # cards flip b1-b2
    "S04_titre": {"in": 60, "flash_hold": 4},       # slam impact = DROP (10.000 s), white over it
    "S05_revele_fonce": {"in": 60},
    "S06_boost_chaleur": {"in": 60, "cap_pos": "top"},  # out before the spin-out (S08's subject)
    "S07_virage_trop_vite": {"in": 60,              # push toward the corner badge from b3
                             "zoom": [(60, 1.0, 0.5, 0.5), (200, 1.3, 0.40, 0.62)]},
    "S08_tete_a_queue": {"in": 60},
    "S09_aspiration": {"in": 60},
    "S10_adrenaline": {"in": 60},
    "S11_garage": {"in": 56, "sfx_db": -8.0},       # ends as the card lands in Léa's stable
    "S12_un_a_six": {"in": 60},
    "S13_meme_ecran": {"in": 60},                   # handoff card b1-b2, click on b3
    "S14_en_ligne": {"in": 60},                     # cut on the « Lancer la course » press
    "S15_editeur": {"in": 60},
    "S16_musique": {"in": 60},
    "S17_pistes": {"in": 60},                       # whip-pans inside, done in Godot
    "S18_peloton": {"in": 60},
    "S19_dernier_tour": {"in": 60,                  # never still on the peak of the cue
                         "zoom": [(0, 1.0, 0.5, 0.5), (200, 1.15, 0.5, 0.45)]},
    "S20_photo_finish": {"in": 68},                 # Léa over the line on b1, Inès beside her on b8
    "S21_podium": {"in": 60},                       # blocks rise from the HIT, Léa lands on b5
    "S22_carte_finale": {"in": 60, "flash_at": [400],  # 47.1 button hit; Godot fades to black
                         "zoom": M.punch(400, 1.035, cy=0.42, decay=40)},
}
NO_CAPTION = {"S04_titre", "S22_carte_finale"}      # their text is the title card itself
FLASH = {"flash_white"}                             # 2 frames white, then 10 frames decay
WHIP = {"whip_pan"}                                 # horizontal blur, 6 frames each side
FADE_IN_FRAMES = 50                                 # 2 beats from black at 1.1
HITS_GAIN_DB = 0.0                                  # 0 = the cue exactly as mixed (bed + hits)
GRADE = "eq=contrast=1.035:saturation=1.03:gamma=0.99,vignette=angle=0.42:eval=init"


def storyboard() -> list[dict]:
    shots = json.loads((ROOT / "tools/trailer/storyboard.json").read_text())["shots"]
    out, frame = [], 0
    for s in shots:
        if s["start_frame"] != frame:
            raise SystemExit(f"storyboard gap at {s['id']}: {s['start_frame']} != {frame}")
        e = dict(EDL[s["id"]])
        e.update(id=s["id"], start=frame, frames=s["frames"], transition=s.get("transition_in"),
                 text="" if s["id"] in NO_CAPTION else (s.get("text") or ""),
                 cap_beat=e.get("cap_beat", s.get("text_in_beat") or 1))
        out.append(e)
        frame += s["frames"]
    return out


def clip(sid: str) -> Path:
    return SHOTS / sid / f"{sid}.mkv"


def check_sources(shots: list[dict]) -> None:
    for s in shots:
        p = clip(s["id"])
        if not p.exists():
            raise SystemExit(f"missing {p}: run tools/trailer/capture.sh {s['id']}")
        n = edit_check.frame_count(p)
        if s["in"] + s["frames"] > n:
            raise SystemExit(f"{s['id']}: needs frames {s['in']}..{s['in'] + s['frames']}, has {n}")


def build_graph(shots: list[dict], captions: dict[str, Path]) -> tuple[list[str], str]:
    """ffmpeg inputs + filter_complex. Shots first, then caption PNGs, then music."""
    inputs: list[str] = []
    for s in shots:
        inputs += ["-i", str(clip(s["id"]))]
    f: list[str] = []
    for i, s in enumerate(shots):
        zoom = f"{M.zoom_filter(s['zoom'], FPS)},setpts=N," if s.get("zoom") else ""
        f.append(f"[{i}:v]trim=start_frame={s['in']}:end_frame={s['in'] + s['frames']},"
                 f"settb=1/{FPS},setpts=N,{zoom}format=yuv420p,setsar=1[v{i}]")
    total = sum(s["frames"] for s in shots)
    f.append("".join(f"[v{i}]" for i in range(len(shots))) + f"concat=n={len(shots)}:v=1:a=0,"
             f"{GRADE},fade=in:0:{FADE_IN_FRAMES}[g0]")
    last = "g0"
    k = 0
    for s in shots:                       # whip-pans: blur grows toward the cut frame
        if s["transition"] in WHIP:
            c = s["start"]
            for half, sigma in ((6, 10), (4, 20), (2, 34)):
                k += 1
                f.append(f"[{last}]gblur=sigma={sigma}:sigmaV=0:"
                         f"enable='between(n,{c - half},{c + half - 1})'[g{k}]")
                last = f"g{k}"
    flashes = [(s["start"], s.get("flash_hold", 2)) for s in shots if s["transition"] in FLASH]
    flashes += [(s["start"] + n, 2) for s in shots for n in s.get("flash_at", [])]
    for c, hold in flashes:               # white flashes on the hits: `hold` white frames, decay
        k += 1
        f.append(f"color=c=white:s={W}x{H}:r={FPS}:d={(hold + 10) / FPS},format=rgba,"
                 f"fade=out:st={(hold - 1) / FPS}:d={11 / FPS}:alpha=1,settb=1/{FPS},setpts=N+{c}[fl{k}]")
        f.append(f"[{last}][fl{k}]overlay=eof_action=pass:format=auto[g{k}]")
        last = f"g{k}"
    ci = len(shots)
    for s in shots:                       # captions: 6-frame slide in from the left, cut out
        if s["id"] not in captions:
            continue
        inputs += ["-loop", "1", "-framerate", str(FPS), "-t", str(total / FPS),
                   "-i", str(captions[s["id"]])]
        t0 = (s["start"] + (s["cap_beat"] - 1) * 25) / FPS
        x0, d = edit_captions.MARGIN, 6 / FPS
        x = f"if(lt(t-{t0:.6f},{d:.6f}),-w+({x0}+w)*(1-pow(1-(t-{t0:.6f})/{d:.6f},3)),{x0})"
        y = (str(edit_captions.MARGIN) if s.get("cap_pos") == "top"
             else f"{H}-{edit_captions.MARGIN}-h")
        n0, n1 = s["start"] + (s["cap_beat"] - 1) * 25, s["start"] + s["frames"] - 1
        k += 1
        f.append(f"[{last}][{ci}:v]overlay=x='{x}':y='{y}':eval=frame:format=auto:"
                 f"enable='between(n,{n0},{n1})'[g{k}]")
        last = f"g{k}"
        ci += 1
    f.append(f"[{last}]trim=end_frame={total},format=yuv420p[vout]")
    f.append(audio_graph(shots, inputs, total))
    return inputs, ";".join(f)


def audio_graph(shots: list[dict], inputs: list[str], total: int) -> str:
    """Music (bed + hits, = the cue as mixed) + optional SFX from a few shots, safety limiter."""
    m = TRAILER / "music"
    bed = sum(1 for a in inputs if a == "-i")
    inputs += ["-i", str(m / "trailer_bed.wav"), "-i", str(m / "trailer_hits.wav")]
    g = [f"[{bed}:a]aformat=sample_rates=48000:channel_layouts=stereo[bed]",
         f"[{bed + 1}:a]aformat=sample_rates=48000:channel_layouts=stereo,"
         f"volume={HITS_GAIN_DB}dB[hits]"]
    mix = ["[bed]", "[hits]"]
    for i, s in enumerate(shots):
        if "sfx_db" not in s:
            continue
        a, d = s["in"] / FPS, s["frames"] / FPS
        ms = round(s["start"] * 1000 / FPS)
        g.append(f"[{i}:a]atrim=start={a:.6f}:duration={d:.6f},asetpts=PTS-STARTPTS,"
                 f"aresample=48000,aformat=channel_layouts=stereo,afade=in:d=0.01,"
                 f"afade=out:st={d - 0.03:.4f}:d=0.03,volume={s['sfx_db']}dB,"
                 f"adelay={ms}|{ms}[sfx{i}]")
        mix.append(f"[sfx{i}]")
    g.append("".join(mix) + f"amix=inputs={len(mix)}:normalize=0:duration=first,"
             f"alimiter=limit=0.79:attack=1:release=60:level=false,"
             f"atrim=duration={total / FPS:.6f}[aout]")
    return ";".join(g)


def render(shots: list[dict], captions: dict[str, Path], out: Path, fast: bool) -> None:
    inputs, graph = build_graph(shots, captions)
    (WORK / "filter_graph.txt").write_text(graph.replace(";", ";\n"))
    venc = (["-c:v", "libx264", "-preset", "ultrafast", "-crf", "23"] if fast else
            ["-c:v", "libx264", "-preset", "slow", "-crf", "18", "-profile:v", "high",
             "-g", "120", "-bf", "3"])
    cmd = ["ffmpeg", "-hide_banner", "-v", "error", "-y", *inputs,
           "-/filter_complex", str(WORK / "filter_graph.txt"),
           "-map", "[vout]", "-map", "[aout]", *venc, "-pix_fmt", "yuv420p", "-r", str(FPS),
           "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
           "-color_range", "tv", "-c:a", "aac", "-b:a", "256k", "-ar", "48000",
           "-movflags", "+faststart", str(out)]
    subprocess.run(cmd, check=True)


def render_720(src: Path, out: Path) -> None:
    subprocess.run(["ffmpeg", "-hide_banner", "-v", "error", "-y", "-i", str(src),
                    "-vf", "scale=1280:720:flags=lanczos", "-c:v", "libx264", "-preset", "slow",
                    "-crf", "21", "-profile:v", "high", "-pix_fmt", "yuv420p",
                    "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
                    "-c:a", "copy", "-movflags", "+faststart", str(out)], check=True)


def main() -> None:
    args = set(sys.argv[1:])
    WORK.mkdir(parents=True, exist_ok=True)
    shots = storyboard()
    out = TRAILER / "chaleur_trailer.mp4"
    if "--check" not in args:
        check_sources(shots)
        captions = edit_captions.render_all(shots, WORK / "captions")
        render(shots, captions, out, fast="--fast" in args)
        if "--fast" not in args:
            render_720(out, TRAILER / "chaleur_trailer_720p.mp4")
    edit_check.run(out, shots, WORK, TRAILER)


if __name__ == "__main__":
    main()
