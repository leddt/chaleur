# Board renderer (`presentation/board/`)

`BoardView` (a `Control`, `board_view.gd`: camera and mouse input, on top of `board_stage.gd`:
layers, cars, animations, ghosts, popups; overlays in `board_overlays.gd`) draws a `TrackModel` and animates the cars. It renders into
its own `SubViewport` (world coordinates = track units; the camera is the viewport's
canvas transform), so particles and marks stay in world space while the camera moves.

```gdscript
var board := BoardView.new()
board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
add_child(board)
board.set_insets(230, 52, 0, 200)          # screen px hidden by the HUD (left, top, right, bottom)
board.set_track(TrackLibrary.load("limoilou"))
board.add_car(p, Palette.player_color(color_index), seat_number)
board.place_cars(positions)                # {p: {"progress", "spot"}} or [{"p", "progress", "spot"}]
board.time_scale = 1.0                     # Settings.anim_speed: 1.0, 1/1.6, 0 = instant
```

## Director API (all awaitable; each returns when its animation is over)

| Call | What it shows |
|---|---|
| `await move_car(p, path: Array[int], spots: Array[int] = [], duration_scale := 1.0, effect := MoveEffect.NORMAL)` | Drives space by space through `path` (the `move` event's progress list, without the start). `spots`: one per path entry, or only the final spot (lane kept until the last space), or empty (keep lane). Gentle overall ease with a slight ease per space, exhaust puffs, drift/lean in corners. `MoveEffect.SLIPSTREAM` adds draft streaks. ~0.17 s per space. Emits `car_entered_space(p, progress)` per space (SFX ticks). |
| `await bump_car(p)` | Blocked: lunge, sparks, spring back. |
| `await spin_out_car(p, back_to: {"progress", "spot"})` | Two turns while sliding back, smoke, persistent skid marks (fade after ~40 s). |
| `await celebrate_finish(p)` | Confetti burst. |
| `await corner_popup(corner_id, text, kind := PopupKind.OK)` | Badge flash + caption (`OK` green, `WARN` mustard, `DANGER` red-orange). Returns once popped in; it fades by itself after ~2.4 s. `text` comes from `ui/text`. Kept inside the free view area. |
| `await focus_car(p)` / `follow_car(p)` | Camera follows the car (closer zoom). `follow_car` does not wait. |
| `await fit_all()` | Whole track in the free area. |
| `recenter()` | Back to automatic camera after manual pan/zoom. |
| `show_ghost(p, progress, spot)` / `hide_ghost(p := -1)` | Translucent, lightened preview car (slipstream target, plan preview). |
| `frame_span(p, to_progress)` | Camera frames the car and the track up to `to_progress` (plan reach, corner just crossed). Does not wait. |
| `await set_car_visible(p, shown, animate := false)` / `is_car_visible(p)` | Shows / hides (fades) a car: Hall of Fame cars leave the board. |
| `highlight_car(p)` / `clear_highlight()` | Pulsing ring in the player's colour (one car at a time). |

To act during an animation (e.g. caption mid-move), start the coroutine without `await`
from a helper and wait on your own signal (see `Job` in `board_demo.gd`).

Other: signal `view_changed(user_override)` (show a "recentrer" button while true),
`world_to_screen(world)`, `car_position(p)`, `zoom()`, `track()`, `clear_cars()`.

Input: mouse wheel zooms at the cursor, drag (left/middle/right) pans, double-click recentres.

## Look

A printed premium board-game board: flat vector tones, thin keylines, soft baked
shadows, no pixel grain. Everything is data-driven by `TrackStyle` colours and the
`TrackGround` theme (5 presets: grass, dirt, sand, snow, rock).

Layers (bottom → top): ground (`ground_layer.gd`, `shaders/ground.gdshader`: flat field,
broad smooth drift, lighter apron toward the road, baked drop shadows) → road
(`road_layer.gd`: ink keyline, race-line lip, outer lip, flat asphalt with a slow tonal
drift) → markings (`markings_layer.gd` + `kerb_painter.gd`: kerbs on a continuous band
with a keyline, lane divider, separators, start grid, chequered line, corner lines) →
scenery (`decor_layer.gd`: rocks `decor_rocks.gd`, bleachers + tidy muted crowd
`decor_bleachers.gd`, tree canopies `decor_trees.gd` drawn in four global passes so clumps
read as one mass) → skid marks → ghosts → cars → particles → faint drifting cloud shade →
corner signs → popups. `board_layers.gd` owns the printed layers and their masks (setup,
editor refreshes). Strokes and filled shapes go through `ink.gd`: Godot's anti-aliasing
feather is in drawing units, so the stroked layers (road, markings, scenery) are drawn
at k × world scale inside a node scaled 1/k, k following the zoom by octaves; edges stay
about a pixel soft at any zoom.

Soft masks (`board_masks.gd` + `mask_baker.gd`): road and scenery drop shadows and the
apron halo are rendered once per track into a throw-away SubViewport (≤ 1024 px a side,
2.5 world units per texel; blur radii in world units), blurred on a worker thread, then
fade in (0.4 s) — the ground never pops. The fade has two groups (road, scenery); an
identical request (same geometry and scenery) bakes nothing; a board detached mid-bake
bakes again when it returns. Scenery shadows also darken the asphalt and paint, so a tree leaning
over the road casts one unbroken shadow. `set_track` with the same track id keeps the
current masks until the new ones are ready; `EditorBoard` debounces re-bakes
(`MASK_DEBOUNCE`) so drags never wait on a bake; during a drag the stale group (road or
scenery) dims out until the re-bake. Colour edits (`refresh_layers(STYLE)`)
only touch uniforms and small redraws (`restyle` on each layer). Smooth variation uses
band-limited gradient noise (`shaders/noise.gdshaderinc`: 1–3 octaves, each faded out by
`fwidth` before it reaches pixel size).

Cars (`car_sprite.gd`) are procedural 1960s open-wheelers, `BoardStyle.CAR_LENGTH` × `CAR_WIDTH`
= 34 × 16 world units (a space is ~37 long): body tinted with the player colour, untinted tyres/cockpit/helmet, upright
number plate, soft shadow. At 1280×720 a car is 37–46 px long at fit zoom on a full-screen
board; with the race HUD insets (230/52/200) fit zoom gives 23–29 px and the follow camera
51–63 px (Limoilou–Orsainville).

Player colours: `Palette.player_color(i)` (the Look autoload's class); `CarColors.color(i)` delegates to it.

Demo / screenshots (off-screen, silent, isolated user data):
`tools/shot.sh res://presentation/board/board_demo.tscn -- --shots=/abs/dir`
(writes 1280×720 PNGs and quits; without `--shots` it loops). Shots: `docs/shots/board/`.
Look comparison (framings of the board-look prototypes, `docs/shots/proto/` vs
`docs/shots/look/`) and frame-time protocol:
`tools/shot.sh res://presentation/board/board_demo_look.tscn -- --out=/abs/dir` or
`-- --perf`; shot 6 (race HUD): `board_demo_race.tscn` (see its header). The board
inside a real race at a given moment: `tools/shot.sh "" -- --scenario=<name> --shots=/abs/dir`
(`session/scenarios/README.md`).
