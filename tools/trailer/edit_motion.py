#!/usr/bin/env python3
"""Edit-side camera moves for tools/trailer/edit.py: push-ins and zoom punches cropped
from the captured 1080p footage (ffmpeg zoompan on a 2x upscale, so the crop moves
by sub-pixels and never jitters).

A shot's EDL entry may carry `"zoom": [(frame, z, cx, cy), ...]`: keyframes in shot
frames (0 = the shot's b1), z = zoom (1 = the full frame), (cx, cy) = the point of
the SOURCE frame (0..1) shown at the centre, clamped so the crop stays inside the
frame. Between two keyframes the move eases (smoothstep); before the first and after
the last it holds. Keep z <= ~1.3: it is an upscale of the footage.
"""
from __future__ import annotations

W, H = 1920, 1080


def _ease(f0: int, f1: int) -> str:
    """smoothstep 0..1 of the output frame number `on` between f0 and f1."""
    u = f"clip((on-{f0})/{max(f1 - f0, 1)},0,1)"
    return f"({u})*({u})*(3-2*({u}))"


def _track(keys: list[tuple], i: int) -> str:
    """Piecewise expression of component i (1 = z, 2 = cx, 3 = cy) over the keys."""
    expr = f"{keys[-1][i]}"
    for (f0, *a), (f1, *b) in reversed(list(zip(keys, keys[1:]))):
        v0, v1 = a[i - 1], b[i - 1]
        seg = f"({v0}+({v1}-({v0}))*{_ease(f0, f1)})"
        expr = f"if(lt(on,{f1}),{seg},{expr})"
    return f"if(lt(on,{keys[0][0]}),{keys[0][i]},{expr})"


def zoom_filter(keys: list[tuple], fps: int) -> str:
    """Filter chain (to append after the shot's trim) for the zoom keyframes."""
    keys = sorted(keys)
    z = _track(keys, 1)
    cx, cy = _track(keys, 2), _track(keys, 3)
    # zoompan's x/y = top-left of the crop in the (upscaled) input, clamped inside it.
    x = f"clip(({cx})*iw-iw/zoom/2,0,iw-iw/zoom)"
    y = f"clip(({cy})*ih-ih/zoom/2,0,ih-ih/zoom)"
    return (f"scale={W * 2}:{H * 2}:flags=bicubic,"
            f"zoompan=z='{z}':x='{x}':y='{y}':d=1:s={W}x{H}:fps={fps},setsar=1")


def punch(frame: int, peak: float = 1.04, settle: float = 1.0, cx: float = 0.5, cy: float = 0.5,
          attack: int = 3, decay: int = 22) -> list[tuple]:
    """Keyframes of a zoom punch on `frame`: quick in, slower back out."""
    return [(frame, settle, cx, cy), (frame + attack, peak, cx, cy),
            (frame + attack + decay, settle, cx, cy)]
