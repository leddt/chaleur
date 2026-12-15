# Trailer capture (`tools/trailer/`, `game/trailer/`)

Renders trailer footage from the **real game** (real screens, real engine,
real director) with Godot Movie Maker: 1920×1080, 60 fps fixed time step,
GPU off-screen (headless gamescope), dummy audio driver (nothing ever reaches
the speakers), throwaway user data. Debug only: `game/trailer/` is never
reachable from the game's UI and is excluded from exports (`trailer/*` in
`export_presets.cfg`); it has no `class_name`.

```
game/trailer/
  trailer_main.tscn/.gd     entry scene (capture.sh runs it; args below)
  trailer_shot_core.gd      lifecycle + frame clock (at, wait, at_beat, wait_until…)
  trailer_shot_ui.gd        routes, real clicks, buttons, typing, overlay cards, fades
  trailer_shot_race.gd      scenarios / races, flow hold, plan via UI, autopilot, beats, HUD
  trailer_shot.gd           TrailerShot = all of the above + board camera helpers
  trailer_camera.gd         the camera driver (locks the BoardView camera)
  title_card.gd/.tscn       burning / chrome title card
  card_shot.gd              a card rendered as a shot
  shots/<id>.gd             ONE FILE PER SHOT (auto-discovered by file name)
  cards/<id>.json           one title card per file (auto-discovered)
  tools/finish_search.gd    seed search for the S20/S21 photo-finish race (not a shot)
tools/trailer/capture.sh    render → build/trailer/shots/<id>/<id>.mkv
```

## Capture

```bash
tools/trailer/capture.sh <id>                  # shots/<id>.gd or cards/<id>.json
tools/trailer/capture.sh <id> --seconds 3      # override the duration (quick tests)
tools/trailer/capture.sh <id> --format png     # lossless PNG frames (7x slower)
tools/trailer/capture.sh <id> --keep-frames    # keep the raw Movie Maker output
tools/trailer/capture.sh --all [-j 2]          # every shot and card, N in parallel
tools/trailer/capture.sh --list
```

Output in `build/trailer/shots/<id>/`:
- `<id>.mkv` — footage only (pre-roll trimmed), H.264 crf 10 yuv420p BT.709 tv
  range, 60 fps, + FLAC of the engine mix (SFX only, music bus muted).
- `<id>_sheet.png` — contact sheet, 2 frames/s, 4 per row: **look at it**.
- `marks.json` — `{"start_frame", "frames", "fps"}` (frame 0 of the footage
  in the raw recording); `godot.log` — the Godot output (errors, `Trailer …` lines).

Runs are parallel-safe (own temp project dir, own user data, own output dir).
Exit code 1 + a `capture <id>: …` line on failure (script error, pre-roll
timeout: the log says what was not ready).

Check a capture: the sheet, then single frames
(`ffmpeg -ss 2.5 -i X.mkv -frames:v 1 /tmp/…/f.png` and Read it), smoothness
(`ffmpeg -i X.mkv -vf "signalstats,metadata=print:key=lavfi.signalstats.YDIF:file=d.txt" -f null -`:
YDIF ≈ 0 = a frame identical to the previous one).

Speed (RTX 3080): race shot ≈ 27–30 rendered fps with the default MJPEG AVI
(≈ 0.5× real time; 10.5 s shot → 26 s render + 3.5 s encode), title card
≈ 31 fps. `--format png`: ≈ 5 fps (Godot's PNG encoder, ~185 ms/frame). MJPEG
is written at quality 0.95: visually identical to PNG at 2× zoom (static-area
PSNR ≈ 38 dB, dominated by the paper grain).

## Writing a shot

`game/trailer/shots/<id>.gd` (snake_case id = file name; nothing else to register):

```gdscript
extends "res://trailer/trailer_shot.gd"
## One line: what the shot shows (storyboard ref).

func _init() -> void:
	duration = 6.0          # seconds of footage (<= 0: until timeline() returns)
	bpm = 128.0             # for at_beat(); anim_speed = 1.0 (1.6 = « Rapide »)


func setup() -> void:      # pre-roll: NOT in the footage
	await open_scenario("corner_penalty")   # flow held: nothing plays yet
	cam_lock()                              # camera = current game view, now ours
	cam_car(0, 2.0, 0.0)                    # start framing, instantly


func timeline() -> void:   # t = 0 is the first frame of the footage
	cam_push(1.5, 2.0)                       # slow push-in
	await at(0.5)
	await play_live()                        # the scenario's command plays on screen
	var ev := await beat("corner", 0)        # director starts the corner beat
	cam_shake(8.0, 0.3)
	await at_beat(8)
	cam_release()
```

Lifecycle: `setup()` → wait until ready (no scene change / transition veil,
every visible BoardView's masks baked and faded in, every visible
KitFlameText / KitChromeText baked, your `is_ready_to_roll()`) → 8 settle
frames → **frame 0** → `timeline()` runs while the footage rolls for
`duration` s → `marks.json` → quit. Pre-roll timeout 20 s.

### API (all in `self`; `await` the ones marked ⏳)

Clock (frame-exact: 1 frame = 1/60 s of footage, whatever the render speed)
- `now() -> float`, `frame() -> int` — footage time (in setup(): pre-roll time); `rolling()`.
- ⏳ `at(t)` — until footage time t (absolute). Prefer it to chains of `wait`.
- ⏳ `wait(s)`, ⏳ `frames(n)`, ⏳ `at_beat(n)` (beat n of `bpm`), `beat_seconds(n)`.
- ⏳ `wait_until(cond: Callable, timeout := 15.0) -> bool`.
- Vars: `duration`, `bpm`, `anim_speed` (applied to Settings before setup), `keep_music` (false: the
  captured WAV has no music), `settle_frames` (8), `id`, signal `started`.

Screens / UI
- `screen()` current scene; ⏳ `go(route, params)` (Router.go: `&"main_menu"`, `&"setup"`,
  `&"tracks"`, `&"track_editor"` `{"track_id": id}` / `{"new": true}`, `&"lobby"`, `&"garage"`, `&"results"`…).
- ⏳ `click(control, hold := 0.08)` — real mouse motion + press + release at its centre
  (hover + pressed visuals, the real signal path). `hover_at(pos)`; clear hover with `hover_at(Vector2(-4000, -4000))`.
- `press(button)` — emits `pressed` (no visuals). `find_button("Valider")`, `find_first(pred, root)`.
- ⏳ `type_into(line_edit, "Mon circuit", per_char := 0.06)`.
- `add_card(spec) -> TitleCard` (overlay above everything, see « Title cards »), ⏳ `card.play_in()`, ⏳ `card.play_out()`.
- ⏳ `fade(from_alpha, to_alpha, seconds)` — black veil (fade in from black: `fade(1, 0, 0.5)`).
- `overlay()` — CanvasLayer 90 for your own overlay nodes (survives scene changes).

Races
- ⏳ `open_scenario(name_or_Scenario, hold := true) -> bool` — the real screen at a
  scenario's moment (`tools/shot.sh "" -- --scenario-list`; README in
  `game/session/scenarios/`). Custom moment without touching the catalog:
  `var s := Scenario.new(); s.setup("my", "doc", "orsainville", 5, 2); s.with_seats(1, 6); s.until = Cond.at_step(0, RaceStep.SLIPSTREAM, 3); s.policy = Policies.reckless()`
  (`Cond` = scenario_conditions.gd, `Policies` = scenario_policies.gd; `s.live = true` to open one command
  before and get it in `live`). Check it reaches quickly (the runner caps at `max_commands`).
- ⏳ `start_race({"track", "seats": 4, "humans": 1, "seed": 1, "laps": 0, "garage": "off"|"draft"|"quick"}, hold := false)` — fresh race (never saved); seats Léa, Max, Zoé, Hugo, Inès, Noah (humans first).
- `hold`: the race flow is frozen on arrival (no bot plays; a waiting human still gets
  the plan / checklist on screen, unless bots are still pending in PLAN phase).
  `release_flow()` lets the race go on. ⏳ `play_live(pace := 1.0)` plays the scenario's
  live command (`live = {"p", "cmd"}`): a human plan through the plan UI, other human
  commands submitted, a bot's by releasing the flow; then releases the flow.
- ⏳ `plan(p, gear, cards: Array, pace := 1.0) -> bool` — human p plans through the real UI
  (shifter, each card clicked, « Valider mon plan » clicked). Waits for the plan to open.
- `decide(p) -> Dictionary` — BotDriver's legal command for seat p (BALANCED). Use it for any
  scripted human choice: e.g. `var c := decide(0); await plan(0, c["gear"], c["cards"])`.
- `autopilot(on := true, pace := 1.0)` — human seats play themselves through the UI
  (plans, handoffs, hand covers, checklists, discards) for the rest of the shot.
- ⏳ `beat(type, p := -1, timeout := 30.0) -> Dictionary` — next director beat of that event
  type (`move`, `corner`, `spin_out`, `slipstream`, `cards_revealed`, `plans_revealed`,
  `turn_started`, `round_started`, `finish`… see game/core/README.md). Returns the event.
- ⏳ `idle(timeout)` — no beat playing and no bot about to play.
- `race() -> RaceScreen` (`.hud`, `.director`, `.flow`, `.plan`, `.resolve`, `.beats`), `board() -> BoardView`
  (the race board, else the first visible BoardView: editor, previews).
- `show_hud(on, seconds := 0.0)` — fade the HUD (bars, standings, cockpit, panels, strip,
  captions, flying cards, turn banners) in / out. Pair with `cam_lock(true)`.

Camera (board shots; works on any BoardView, race or editor)
- `cam_lock(full_screen := false)` — take the board camera from the game (the director's
  follow / span requests are ignored until `cam_release()`). The free area is frozen at
  lock time (HUD insets), or the full screen with `true` (when the HUD is hidden).
- `cam_to(world_point, zoom_k, seconds := 1.0, trans, ease)` — zoom_k × the whole-track zoom
  (1 = whole track, ~2.2 = the game's follow zoom, 3–5 = close-up).
- `cam_rect(world_rect, seconds)`, `cam_car(p, zoom_k := 3.0, seconds := 1.0, lead := 20.0)`
  (moves onto car p and keeps tracking it), `cam_push(factor, seconds)` (push-in > 1,
  pull-out < 1; keeps tracking), `cam_drift(pan_per_s: Vector2, zoom_per_s := 0.0)`
  (Ken Burns; 0.05 ≈ +5 %/s), `cam_shake(px := 8.0, seconds := 0.35)`, `cam_release()`.
  Moves are non-blocking: sequence them with `at()` / `wait()`; `cam().is_moving()`.
  Defaults: `Tween.TRANS_SINE`, `Tween.EASE_IN_OUT`.
- Geometry: `car_point(p, lead := 0.0)`, `car_progress(p)`, `track_point(progress, spot := 0.5)`,
  `corner_point(corner_id)` (its sign), `rect_around([points…], margin := 40.0)`.

## Title cards

`game/trailer/cards/<id>.json` renders as a shot (`capture.sh <id>`); `add_card(spec)`
puts the same card over footage (`"bg": "none"`). Build cards in `setup()` (their flames /
chrome bake before frame 0), animate in `timeline()`. Spec (all optional but `text`):

| key | default | |
|---|---|---|
| `text` | — | main line (short original French copy from the storyboard; never rule text) |
| `style` | `flame` | `flame` (KitFlameText TITLE), `chrome` (KitChromeText), `plain` |
| `size` | 110 | font size, logical px at 1280×720 (×1.5 on the 1080p frame) |
| `flames` | 1.0 | flame height factor |
| `sub`, `sub_style`, `sub_size` | "", `chrome`, 40 | sub-line (`chrome` or `plain`) |
| `kerb` | true | red/white kerb between the lines |
| `y` | 0.5 | vertical centre (0..1) |
| `bg` | `dark` | `dark` (the game's backdrop), `black`, `none` (over footage) |
| `intro`, `intro_seconds` | `punch`, 0.5 | `punch`, `slam` (flash + shake on impact), `fade`, `none` |
| `ignite` | 0.9 | seconds for the flames to grow after the intro |
| `outro`, `outro_seconds` | `fade`, 0.35 | `fade` or `cut` |
| `delay`, `duration` | 0.1, 3.0 | card shots only: intro start, shot length |

Inline spec (no file): the entry scene also takes `--trailer-card='{"text": "…"}'`
(id `card`); for the pipeline, prefer a json file or `add_card({...})` in a shot.

## Gotchas (learned the hard way)

- **Movie size**: Movie Maker sizes the movie from the window size override project
  setting (1600×900 here), not from `--resolution`. `project.godot` is the editor's, so
  capture.sh runs a throwaway project dir (symlinks to `game/` + `.godot`, plus an
  `override.cfg` with 1920×1080 and MJPEG quality 0.95). Never add an override.cfg to `game/`.
- **Raw frame N = the frame where `Engine.get_frames_drawn() == N`** (calibrated); the
  shot records frame 0 in marks.json and capture.sh trims there.
- **Async bakes**: board soft masks bake on a worker thread (wall time) then fade 0.4 s;
  flame / chrome texts bake a few frames after entering the tree. The pre-roll waits for
  all visible ones. Anything created during the footage bakes on screen (a card added in
  timeline() shows a plain label for a few frames) → create it in setup(), hidden by alpha.
- **Time**: tweens, timers and the director use process time → frame-exact under the fixed
  60 fps. Wall-clock code (`Time.get_ticks_msec`, threads) is not footage time. Never set
  `anim_speed = 0` (instant: no animation at all).
- **Director pauses**: the game pauses between beats (e.g. ~0.7 s after « Plans révélés »);
  a static camera then gives identical frames. Keep a slow `cam_drift` / `cam_push` going.
- `Router.route_changed` fires before the scene swap is flushed (current_scene is still
  null for a frame); the race helpers wait for it.
- **Held flow**: with bots still to plan, the human's plan opens only after `release_flow()`.
  `plan()` waits for it (30 s max).
- Turn banners (KitBanner) live on their own CanvasLayer under /root, not in the HUD;
  `show_hud(false)` hides them too (also the ones that appear later).
- **Quitting** mid-race leaves the director's beat coroutines pending: « N ObjectDB
  instances were leaked at exit » in godot.log is expected and harmless. Do NOT free the
  screen at the end of a shot: a pending `await` in the timeline then crashes Godot.
- **Determinism**: the race is deterministic (scenario seed / `seed` option, BotDriver);
  particles and flame flicker may differ slightly between runs.
- The mouse is hidden and never drawn (Movie Maker captures the viewport, not the OS cursor);
  clicks are pushed events in canvas coordinates (1280×720 logical, stretched ×1.5).
- Audio: dummy driver; Movie Maker mixes the engine audio itself into the WAV. Never run with
  `CHALEUR_AUDIO=1`. The trailer music is composed separately (tools/music).
- Text on screen: game UI text is real; trailer copy goes in the shot / card files
  (marketing lines, French). No rule text. Fake addresses only: 203.0.113.7 / 192.168.1.42.
- Files ≤ 250 lines; one shot per file so shots can be written in parallel.

Demo shots: `shots/demo_race_pushin.gd` (plan_2p: push-in while Léa plans through the UI,
reveal, track the first car that moves, shake), `cards/chaleur.json` (slam + flames).

## Full pipeline (regenerate the trailer)

```bash
tools/trailer/capture.sh --all -j 2                    # 1. footage: every shot + card (~10 min)
python3 tools/music/linear.py trailer --png            # 2. music cue → build/trailer/music/ (~25 s)
~/.venvs/chaleur-audio/bin/python tools/trailer/edit.py   # 3. edit + checks (~2.5 min)
```

Nothing plays sound: capture runs Godot with the dummy driver (Movie Maker mixes the WAV
itself), the music is rendered offline, the edit is ffmpeg only.

Shot by shot, or after changing one shot: `tools/trailer/capture.sh <id>` (≈ 20 s), then
step 3 (step 2 only when `tools/music/songs/trailer.py` changed). Each capture writes its
own `<id>_sheet.png`: look at it before editing. Godot is launched only by capture.sh
(dummy audio): never set `CHALEUR_AUDIO=1`.

**Photo finish / podium (S20, S21).** Both show the same deterministic race (Limoilou,
1 lap, 6 cars, seed 42): Léa wins on the racing line, Inès on the same space beside her.
It was found with a seed search over real races (every seat, Léa included, plays
BotDriver's legal commands, like every scenario):

```bash
tools/godot.sh --headless -s res://trailer/tools/finish_search.gd -- \
    --tracks=limoilou,orsainville --counts=4,5,6 --seeds=1-60      # prints HIT {json} lines
```
A HIT gives the track / seats / seed, the round, `last_plan_cmd` (0-based index of the last
plan of the finish round: the shot's `moment(..., last_plan_cmd + 1)`), start and end
positions. If an engine change alters the race, re-run it and update S20 / S21.

## Edit (`edit.py`, `edit_motion.py`, `edit_captions.py`, `edit_check.py`)

`edit.py` cuts `build/trailer/shots/<id>/<id>.mkv` onto the storyboard grid
(`storyboard.json`: shot n starts at its `start_frame`, lasts `frames`; 144 BPM = 25 frames a
beat, so every cut is frame-exact) and writes:

- `build/trailer/chaleur_trailer.mp4` — 1920×1080, 60 fps, H.264 High (x264 crf 18 slow),
  yuv420p BT.709, AAC 256k 48 kHz, faststart. 80.000 s = 4 800 frames.
- `build/trailer/chaleur_trailer_720p.mp4` — 1280×720 (crf 21, same audio).
- `build/trailer/contact_sheet.png` (one frame per shot), `contact_seconds.png` (one per second).
- `build/trailer/edit/` — caption plates, `filter_graph.txt` (the whole ffmpeg graph),
  `cuts_N.png` (last frame before / first frame after every cut), `report.json`.

Knobs, all at the top of `edit.py`:
- `EDL`: per shot, `in` = the source frame placed on the shot's b1 (from the shot reports;
  most captures have 60 frames of handle), `cap_beat` (caption beat override), `cap_pos`
  `"top"` for HUD shots whose cockpit fills the bottom, `sfx_db` (that shot's captured game
  SFX mixed under the music; off when absent), `zoom` (edit-side push-in / punch,
  `edit_motion.py`: keyframes `(shot frame, z, cx, cy)` eased by smoothstep, cropped from a
  2x upscale so it never jitters; `M.punch(frame, peak)` = a quick zoom punch; keep z ≤ 1.3),
  `flash_hold` (white frames of that shot's entry flash, default 2), `flash_at` (extra
  2-frame white flashes inside the shot, shot frames).
- Transitions come from `transition_in` in storyboard.json: `flash_white` (2 white frames +
  10 decay), `whip_pan` (horizontal blur growing to the cut, 6 frames each side),
  fade from black on the first 2 beats. S17's inner whip-pans and S22's fade to black are
  rendered in Godot, not here.
- `GRADE`: slight contrast/saturation + soft vignette. `HITS_GAIN_DB`: music = bed + hits
  (0 dB = the cue exactly as mixed); a final limiter at -2.0 dBFS (0.79) catches the SFX layer and keeps the
  AAC true peak under -1 dBTP.
- Captions (`edit_captions.py`): ImageMagick plates in the game's banner style (ink panel,
  mustard bar, kerb, Archivo Black), lower-left 96 px margins, 6-frame slide in on the beat,
  cut with the shot. Text = the storyboard `text` (none for S04, S08, S19, S21, S22).

`edit.py --fast` renders an ultrafast draft (no 720p); `--check` only re-runs the checks:
streams, the cut table (planned frame vs the measured scene change, cue sheet event),
frozen runs (≥ 10 identical frames), black runs, loudness (ebur128: target ≈ -14 LUFS,
true peak ≤ -1 dBTP). Then LOOK at `cuts_N.png` and the contact sheets.
