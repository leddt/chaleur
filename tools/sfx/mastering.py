"""Final processing shared by synthesized and imported cues."""
from __future__ import annotations

import numpy as np

import dsp
from analysis import momentary_max_lufs

PEAK_CEILING_DB = -3.0
# Music stingers play over the music (ducked 6 dB by the Music autoload): they are
# pushed louder through a look-ahead limiter instead of stopping at the peak ceiling.
STINGER_CEILING_DB = -1.0
LIMITED = ("final_lap", "victory")

# Target loudest-100 ms loudness (LUFS-like) per cue. Categories keep the mix
# consistent; per-cue runtime trims in game/audio/sfx_catalog.gd fine-tune.
_UI_SOFT = -27.0
_UI = -22.0
_UI_FIRM = -20.0
_EVENT = -16.0
_BIG = -14.0
TARGETS = {
    "ui_hover": _UI_SOFT,
    "ui_click": _UI, "ui_back": _UI, "card_select": _UI, "card_deselect": _UI,
    "ui_confirm": _UI_FIRM, "ui_error": _UI_FIRM, "card_play": _UI_FIRM, "card_flip": _UI_FIRM,
    "card_draw": _UI_FIRM, "card_shuffle": _UI_FIRM, "card_discard": _UI_FIRM,
    "plan_locked": _UI_FIRM, "handoff": _UI_FIRM,
    "gear_shift": _EVENT, "gear_double": _EVENT, "heat_pay": _EVENT, "cooldown": _EVENT,
    "stress": _EVENT, "adrenaline": _EVENT, "slipstream": _EVENT, "corner_ok": _EVENT,
    "corner_over": _EVENT, "blocked": _EVENT, "car_move": _EVENT,
    "boost": _BIG, "lap": _BIG, "finish": _BIG, "turn_start": _BIG, "round_start": _BIG,
    "spin_out": _BIG, "podium": _BIG,
    "crowd_loop": -24.0,
    "final_lap": -10.0, "victory": -10.0,
}


def trim_tail(x: np.ndarray, floor_db: float = -60.0) -> np.ndarray:
    """Drops trailing samples quieter than floor_db relative to the peak."""
    threshold = np.max(np.abs(x)) * 10 ** (floor_db / 20)
    loud = np.nonzero(np.abs(x) > threshold)[0]
    end = min(len(x), (loud[-1] if len(loud) else 0) + dsp.n_samples(0.02))
    return x[:max(end, 1)]


def master(name: str, x: np.ndarray, loop: bool = False) -> np.ndarray:
    """DC removal, edge fades (one-shots), loudness target, peak ceiling."""
    x = dsp.dc_block(x)
    if not loop:
        x = dsp.fade_edges(trim_tail(x), 0.0015, 0.015)
    gain_db = TARGETS[name] - momentary_max_lufs(x)
    if name in LIMITED:
        return limit(x * 10 ** (gain_db / 20), STINGER_CEILING_DB)
    peak = np.max(np.abs(x)) + 1e-12
    gain_db = min(gain_db, PEAK_CEILING_DB - 20 * np.log10(peak))
    return x * 10 ** (gain_db / 20)


def limit(x: np.ndarray, ceiling_db: float = -1.0, attack_s: float = 0.003, release_s: float = 0.08) -> np.ndarray:
    """Look-ahead peak limiter: the gain reaches its value `attack_s` before each peak
    (running minimum over the look-ahead, then a causal box average: never above the
    gain a sample needs) and recovers with a one-pole release. |out| <= ceiling."""
    c = 10 ** (ceiling_db / 20)
    need = np.minimum(1.0, c / np.maximum(np.abs(x), 1e-12))
    w = max(1, dsp.n_samples(attack_s))
    g, span = need.copy(), 1
    while span < w:                                    # running min over [i, i + w)
        step = min(span, w - span)
        g[:-step] = np.minimum(g[:-step], g[step:])
        span += step
    cs = np.concatenate([np.zeros(w), np.cumsum(np.concatenate([np.ones(w), g]))])
    g = (cs[2 * w:] - cs[w:-w]) / w                    # causal box average of length w
    k = 1.0 - np.exp(-1.0 / max(1, dsp.n_samples(release_s)))
    out = np.empty_like(g)
    prev = 1.0
    for i, v in enumerate(g.tolist()):
        prev = v if v < prev else prev + (v - prev) * k
        out[i] = prev
    return np.clip(x * out, -c, c)
