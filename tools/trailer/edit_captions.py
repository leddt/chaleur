"""Caption plates for the trailer edit (ImageMagick → RGBA PNG, composited by ffmpeg).

Style of the game's turn banners (ui/kit/kit_banner.gd): ink panel, mustard bar on the
left, red/white kerb under it, text in Look.FONT_DISPLAY (Archivo Black), Look.TEXT colour.
"""
from __future__ import annotations

import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FONT = ROOT / "game/assets/fonts/ArchivoBlack-Regular.ttf"
MARGIN = 96          # px from the left and bottom edges at 1080p (storyboard)
SIZE = 50            # font size, px
PAD_X, PAD_Y = 34, 20
BAR = 12             # mustard bar width
KERB_H, KERB_STRIPE = 9, 20
INK, TEXT, MUSTARD = "#17181bf0", "#f1ebdd", "#eaa519"
RED, WHITE = "#c8372a", "#efe7d4"


def _magick(*args: str) -> str:
    return subprocess.run(["magick", *args], check=True, capture_output=True,
                          text=True).stdout.strip()


def render(text: str, out: Path) -> Path:
    tmp = out.with_suffix("")
    label = Path(f"{tmp}_label.png")
    stripe = Path(f"{tmp}_stripe.png")
    _magick("-background", "none", "-fill", TEXT, "-font", str(FONT), "-pointsize", str(SIZE),
            f"label:{text}", "-trim", "+repage", str(label))
    tw, th = (int(v) for v in _magick(str(label), "-format", "%w %h", "info:").split())
    w = BAR + PAD_X * 2 + tw
    h = PAD_Y * 2 + th + KERB_H
    _magick("-size", f"{KERB_STRIPE * 2}x{KERB_H}", f"xc:{RED}", "-fill", WHITE, "-draw",
            f"rectangle {KERB_STRIPE},0 {KERB_STRIPE * 2 - 1},{KERB_H - 1}", str(stripe))
    _magick("-size", f"{w}x{h}", f"xc:{INK}",
            "-fill", MUSTARD, "-draw", f"rectangle 0,0 {BAR - 1},{h - KERB_H - 1}",
            "(", "-size", f"{w}x{KERB_H}", f"tile:{stripe}", ")",
            "-geometry", f"+0+{h - KERB_H}", "-composite",
            str(label), "-geometry", f"+{BAR + PAD_X}+{PAD_Y}", "-composite",
            "(", "+clone", "-background", "black", "-shadow", "55x10+0+6", ")",
            "+swap", "-background", "none", "-layers", "merge", "+repage", "-depth", "8",
            str(out))
    label.unlink()
    stripe.unlink()
    return out


def render_all(shots: list[dict], folder: Path) -> dict[str, Path]:
    folder.mkdir(parents=True, exist_ok=True)
    return {s["id"]: render(s["text"], folder / f"{s['id']}.png") for s in shots if s["text"]}
