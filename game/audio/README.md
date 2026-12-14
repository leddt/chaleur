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
| `Music.set_context(&"ctx", immediate := false)` | Switches the mix of the current song (contexts below). Starts the main theme if silent; fades start on the next bar line, linear amplitude. |
| `Music.request(&"song", &"ctx", immediate := false)` | Song change: the new song starts on the next bar line of the one heard, equal-power deck crossfade (at once when silent or `immediate`). Same song = context change, position kept. A newer request before that bar wins (going back to the song still heard cancels the switch). |
| `Music.play_stinger(&"final_lap" \| &"victory") -> bool` | One-shot of the current song (of the pending song when a switch waits for its bar line), started on the next bar line. The music ducks `STINGER_DUCK_DB` (-6 dB, 50 ms attack) under it and comes back over its last bar. |
| `Music.prefetch(&"song")` | Loads a song on a background thread (setup does it for the race's song before the screen change). |
| `Music.quit_game(exit_code := 0)` | Quit path for the whole game (menu « Quitter », editor, scenario driver; via `ScreenMusic.quit_game`): `shutdown()`, 0.1 s for the audio thread to drop its playbacks, then `quit()`. Without it the stems leak at exit. |
| `Music.seconds_to_next_bar() -> float`, `Music.bar_seconds() -> float` | For syncing visuals (and the race mood's dwell) to the music. |
| `Music.current_song_id`, `Music.current_context` | Last request: the song may still be pending (it starts on the next bar line of the one heard). |

The `Music` bus (`bus_layout.tres`, -4 dB) ends in an `AudioEffectHardLimiter` (ceiling -1 dB):
a stinger over `final_lap` or a future hot mix cannot clip into Master.

### Contexts

| Context | Where |
|---|---|
| `menu` | Main menu, « Circuits », Options, Comment jouer |
| `lobby` | Setup, online lobby, **track editor** (soft mix of the track's song) |
| `garage` | Garage draft / review (the race's song) |
| `race_calm` | Race, players **deciding**: plan, React choices, discard, hot-seat handoffs, waiting on a remote seat or a bot |
| `race_tense` | Race, the **turn resolving** on screen: from the plans reveal (cards, moves, corners, slipstream…); held 4 bars between the beats of a resolution, 1 bar once planning comes back |
| `final_lap` | Final lap (leader on the last lap of a 2+ lap race) while resolving; `final_lap` stinger on the lap beat |
| `final_lap_calm` | Final lap while deciding: the calm bed with a hint of the groove (hand-written in each song's `MIXES`; a song without one gets bed stems 35 % of the way to `final_lap`, busy stems capped at 0.15, `tools/music/song_tres.py`) |
| `podium` | Race over, results (`victory` stinger) |

The race context comes from `presentation/race/music_mood.gd` (`MusicMood`, a child of the
race flow), fed by the director's beats and busy state, not the core phase alone: beats in
`TENSE_BEATS` start a tense run, other RESOLVE beats only keep it going (a React click alone
stays calm), `round_started` ends it. Tense holds `DWELL_BARS_RESOLVE` (4) bars after the
last beat while the turn is still resolving (bot thinking, a human's React or discard
choice: a quick one keeps one tense run, only a long deliberation turns calm, once), and
`DWELL_BARS` (1) once planning comes back. `race.gd` marks beats as ignored when skipped
(« Passer ») or played instantly with no local human: instant bot-only races never pump the
music, while a human at Instantanée speed still gets the dwell after each reveal.

### Songs (`MusicCatalog`, `music_catalog.gd`)

| Id | French title (`Txt.Music`) | Style | BPM / key | Stems | Used by |
|---|---|---|---|---|---|
| `ligne_droite` | Ligne droite | night synthwave | 117.6, F# minor | drums_light drums_full bass harmony lead drive fx | **main theme** (`MusicCatalog.MAIN_THEME`) |
| `paddock_74` | Paddock 74 | 70s rally funk-rock | 105, E dorian | drums_light drums_full bass harmony drive brass lead | new editor tracks (`NEW_TRACK_SONG`), default pool |
| `reel_du_pilote` | Reel du pilote | fiddle reel + electro beat | 126, D major | drums_light drums_full bass harmony drive lead air | Limoilou, default pool |
| `grille_de_depart` | Grille de départ | big-beat electro-rock | 135, E minor | hats breaks sub riff filtre stabs sirene | Orsainville, default pool |
| `coop` | Coop | Antronical loops (third party) | 120, A minor | drums synth chords lead pad | editor choice only |

**Song per track.** Every track has a song: the track document's optional `"music"` key
(song id, `game/track/README.md`), else `MusicCatalog.default_for_track(id)` (FNV-1a of the
track id over `DEFAULT_POOL`, the same on every install). An id this build does not know
falls back to that default (TrackValidator warning `music_unknown`). `MusicCatalog.for_track(id,
document)` is the one rule; screens use `ui/screens/common/screen_music.gd`
(`race_song()`, `play(song, ctx)`):
- menus, setup, lobby, « Circuits »: the main theme (`screen_base.music_song` default);
  Options / Comment jouer keep whatever plays (they open from the race too);
- race, Garage, results: the match's track song (`Session.track_id` + `track_model().document`),
  so online clients hear the host's choice (the document travels) and resumed saves the
  embedded one;
- track editor: the edited track's song in `lobby`, following the « Musique » choice at
  once; leaving goes back to the main theme (next screen).
The setup / lobby previews do not switch songs while browsing tracks: one crossfade per
click would be busy, and the menus keep one identity (decision, cheap to revisit).

Data: `music/library.tres` maps each song id to its `DynamicMusicSong` `.tres` path; a song
(its stems are ~9 MB of Ogg data) loads when first requested and is freed when no deck
plays it (`DynamicMusicLibrary.find_song`, `prefetch`). A song resource: bpm, stems with
measured `trim_db`, one `DynamicMusicMix` per context, stingers.
`DynamicMusicSong.validation_errors()` checks ids, levels, whole-bar loop lengths.
New synthesized songs: write `tools/music/songs/<id>.py` and render it
(`tools/music/README.md`), then `tools/music/song_tres.py build <id>` (module → `.tres`:
trims from `tools/sfx/measure_stems.py --stereo`, contexts scaled to the loudness targets
below), register in `library.tres`, `MusicCatalog.SONGS` and `Txt.Music`, run
`tools/music/song_tres.py loudness` (writes `music/loudness.json`, checked by the GUT suite)
and `tools/godot.sh --headless --import`. Stems import with `loop=false` like coop:
`MusicDeck` loops its own copies. Hand-written songs (coop): `song_tres.py fit coop`.

### Loudness

Each song's `MIXES` set the balance inside a context; `song_tres.py` then scales every level
of the context by one factor so its integrated loudness (BS.1770-style, levels × trims,
before the Music bus) hits the same target on every song:

| Context | menu | lobby | garage | race_calm | final_lap_calm | race_tense | final_lap | podium |
|---|---|---|---|---|---|---|---|---|
| Target (LUFS) | -16.0 | -18.5 | -17.0 | -21.0 | -19.0 | -14.8 | -14.0 | -15.5 |

race_tense is 6.2 dB over race_calm and final_lap 5 dB over final_lap_calm; every song lands
within 0.05 dB (`loudness.json`; the GUT suite checks ±0.5 dB and a spread under 1 dB).
Stems are mastered to -18 LUFS (trims ≈ 0 for the synthesized songs; coop keeps its mono-meter
trims). Peaks before the bus: up to +1.1 dBTP (coop final_lap), -2.9 dBTP after the bus's
-4 dB, and the bus limiter catches stinger overlaps. Stingers: loudest 400 ms at -11 LUFS
(synthesized songs) or about -14.5 (coop's `stingers/*.wav`), 5–10 LU over the ducked music.
Per-context metrics and spectrograms: `docs/audio/README.md`.

## `Settings` autoload (`res://session/settings.gd`)

`Settings.get_volume(&"Music")` / `set_volume(bus, 0..1)` for `Master Music Sfx Ui Ambience`;
properties `anim_speed` (`ANIM_NORMAL` 1.0, `ANIM_FAST` 1.6, `ANIM_INSTANT` 0), `fullscreen`,
`show_hints`, `noray_server` (default empty, as v1), `last_seats` (`[{name, color_index,
kind: "human"|"bot", bot_level}]`); helpers `scaled_duration(seconds)`, `is_instant()`; signal
`changed(key)`; `save()` flushes (setters already queue a save). File: `user://settings.cfg`.
