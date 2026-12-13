# Audio (`game/audio/`)

Standalone layer: depends on nothing but Godot and its own assets. Sounds are triggered by the
presentation (director beats, UI kit), never by parsing logs. Buses (`bus_layout.tres`):
`Master` → `Music`, `Sfx`, `Ui`, `Ambience`; their dB values are mix trims, the user volume
(Settings) is applied on top.

## `Sfx` autoload (`sfx.gd`)

| Call | Effect |
|---|---|
| `Sfx.play(&"cue", opts := {}) -> bool` | One-shot from a 16-voice pool. `opts`: `pitch` (base scale), `pitch_var` (± random), `volume_db` (added), `bus`. False if unknown, looping or rate-limited. |
| `Sfx.play_ui(&"cue" = &"ui_click") -> bool` | Same, forced to the `Ui` bus. |
| `Sfx.engine_rev(speed: int) -> bool` | `car_move` pitched/louder with speed (0..16+). |
| `Sfx.stop(&"cue", fade := 0.0)` | Stops (or fades) every voice of a cue, e.g. `podium` when leaving results. |
| `Sfx.start_ambience(fade := 2.0)` / `stop_ambience(fade := 2.0)` / `is_ambience_playing()` | Looping `crowd_loop` on `Ambience`. |
| `Sfx.bind_button(button, press_cue := &"ui_click", hover := true)` | For plain `Button`s: click on press, `ui_hover` on mouse-over of enabled buttons. Idempotent. `KitButton` plays the same cues itself (via `KitFx.sfx`). |

Cues (binding names, defaults in `sfx_catalog.gd`: bus, volume, pitch variation, min interval,
max voices): `ui_click ui_hover ui_confirm ui_back ui_error card_select card_deselect card_play
card_flip card_draw card_shuffle card_discard gear_shift gear_double heat_pay cooldown stress boost
adrenaline car_move slipstream corner_ok corner_over spin_out blocked lap finish podium turn_start
handoff plan_locked round_start crowd_loop`. Assets and how they are made: `tools/sfx/README.md`.

Suggested event mapping (director): `plans_revealed` gear change → `gear_shift`/`gear_double`;
`cards_revealed` → `card_flip`; `flip` cause stress → `stress`, boost → `boost`; `move` →
`engine_rev(spaces)`; `move` cause slipstream → `slipstream`; `heat_paid` → `heat_pay`;
`cooldown` → `cooldown`; `adrenaline_used` → `adrenaline`; `corner` ok → `corner_ok`, else
`corner_over`; `spin_out` → `spin_out`; `blocked` → `blocked`; `discard` → `card_discard`;
`draw` → `card_draw` (`card_shuffle` if reshuffled); `lap` → `lap`; `finish_crossed` → `finish`;
`round_started` → `round_start`; `turn_started` → `turn_start`; hot-seat handoff → `handoff`;
own plan submitted → `plan_locked`; results screen → `podium`.

## `Music` autoload (`music.gd`)

| Call | Effect |
|---|---|
| `Music.set_context(&"ctx", immediate := false)` | Contexts: `menu`, `lobby` (also setup), `garage`, `race_calm` (planning), `race_tense` (resolution / close racing), `final_lap`, `podium`. Starts the default song if silent; fades start on the next bar line, linear amplitude. |
| `Music.request(&"song", &"ctx", immediate := false)` | Song change (equal-power deck crossfade). Same song = context change, position kept. |
| `Music.play_stinger(&"final_lap" \| &"victory") -> bool` | One-shot started on the next bar line. |
| `Music.seconds_to_next_bar() -> float` | For syncing visuals to the music. |
| `Music.current_song_id`, `Music.current_context` | Last request. |

Data: `music/library.tres` → `music/coop.tres` (`DynamicMusicSong`: bpm, stems with measured
`trim_db` from `tools/sfx/measure_stems.py`, one `DynamicMusicMix` per context, stingers).
`DynamicMusicSong.validation_errors()` checks ids, levels, whole-bar loop lengths.

## `Settings` autoload (`res://session/settings.gd`)

`Settings.get_volume(&"Music")` / `set_volume(bus, 0..1)` for `Master Music Sfx Ui Ambience`;
properties `anim_speed` (`ANIM_NORMAL` 1.0, `ANIM_FAST` 1.6, `ANIM_INSTANT` 0), `fullscreen`,
`show_hints`, `noray_server` (default empty, as v1), `last_seats` (`[{name, color_index,
kind: "human"|"bot", bot_level}]`); helpers `scaled_duration(seconds)`, `is_instant()`; signal
`changed(key)`; `save()` flushes (setters already queue a save). File: `user://settings.cfg`.
