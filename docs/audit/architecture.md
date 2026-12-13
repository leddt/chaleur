# Architecture audit — `heat` (Chaleur v1) → reuse decisions for `chaleur`

Source audited: `/home/david/code/heat` @ `1efdc39` (Godot 4.7.2, GDScript, GL Compatibility).
Tests: 15 scripts, 126 tests, all passing (run on a scratch copy). No test touches `net/`, `ui/` or `view/` (except painter helpers).

---

## 1. Module map

`game/` (≈21k lines of GDScript without addons; 3 064 of them are the track editor).

| Layer | Files | Responsibility | Depends on |
|---|---|---|---|
| **Autoloads** | `autoload/game.gd` (59) | Session singleton: `mode` (NONE/LOCAL/HOST/CLIENT), `engine`, `local_player_id`, `start_local_race()`, `race_scene_path()` | rules, data |
| | `autoload/ui_theme.gd` | Builds the global `Theme` (`ui/kit/theme_builder.gd`) and puts it on the root | ui/kit |
| | `autoload/sfx.gd` (87) | 9 preloaded one-shot players. Hooks **every** `BaseButton` in the tree via `node_added` for a click sound. `play_for_log_line()` matches substrings of the English engine log | – |
| | `autoload/music.gd` (210) + `audio/*` | Dynamic stem music: 2 decks, `AudioStreamSynchronized`, per-context mixes (`menu`, `lobby`, `race`…), mute stored in `user://chaleur_settings.cfg`. `MusicContextResolver` maps engine state to a context | `data/music/library.tres` |
| | `autoload/tooltip_follow.gd` | Walks the **whole scene tree every frame** to find the tooltip window and pin it to the cursor | – |
| | `Net` = `net/net.gd` (1 019) | Transport (ENet), noray, UPnP, public-IP lookup, lobby state, race start, action routing, snapshots | Game, rules, StateCodec, Noray, SplineTrackFile |
| | `Noray`, `PacketHandshake` | netfox.noray 1.48.4 addon (NAT punch + relay) | netfox.internals |
| **Rules** `rules/` | `game_engine.gd` (1 111) | All rules state + transitions: `Phase` {SETUP, GARAGE_DRAFT, GARAGE_SUMMARY, SHIFT_GEARS, PLAY_CARDS, PLAYER_TURN, RACE_OVER} × `TurnStep` {REVEAL_MOVE, REACT, SLIPSTREAM, CHECK_CORNER, DISCARD, REPLENISH, SETTLE_HEAT}. Public actions return `ActionResult`. **No signals**; it writes English lines to `event_log` | track, player_state, card*, upgrade_effects, deck_factory, CardCatalog |
| | `track.gd` (`HeatTrack`), `heat_corner.gd` | Abstract track: `space_count`, `spots[]`, `corners[]` (`from_space`, `speed_limit`, `id`), laps, start heat/stress, grid rules. **Also** holds `spline_bind` and does file I/O (`catalog()`, `from_id()`) | data/spline_track_bind, data/spline_track_file |
| | `player_state.gd`, `card.gd`, `card_pile.gd`, `deck_factory.gd`, `upgrade_effects.gd` (306), `action_result.gd` | Player data, cards, piles, decks, garage upgrade symbol resolution | data/card_catalog |
| **Data** `data/` | `card_catalog.gd`, `card_definition.gd`, `card_symbol.gd`, `card_data.gd`, `cards/*.tres`, `garage_deck_*` | Card definitions (Resources) | Palette |
| | `race_options.gd` | Garage toggles (`to_dict/from_dict`) | – |
| | `spline_track_file.gd` | JSON I/O for `res://tracks` and `user://tracks`, listing, validation | – |
| | `track_spline.gd` | Closed Bézier spline model (AUTO_SMOOTH / TENSION / FREE points) → `Curve2D` | – |
| | `track_segmenter.gd` (594) | Spline → space frontiers (3 algorithms), ribbons, slot poses, hit-tests | track_spline |
| | `spline_track_bind.gd` (285) | Runtime track: doc → spline → segmentation → corners/kerbs/flips; play↔geom index mapping; `to_heat_track()`; car poses | segmenter, **view/SplineTrackPainter** consts |
| | `track_colors.gd`, `track_asphalt.gd` | `colors` block parse/serialize | Palette |
| | `track_ground.gd` (204) | `ground_theme` presets + shader `ColorRect` attach + cloud shadows + **z-index constants for the board** | shaders |
| | `track_decor.gd` (917) | `decorations` parse/serialize **plus** procedural drawing, MultiMesh dot shaders, image stamping for icons, editor hit-tests/handles | shaders, TrackColors, ui icons |
| | `palette.gd` | Brand colors | – |
| **Net** `net/` | `net.gd`, `state_codec.gd` (254) | See §3 | |
| **UI** `ui/` | `main_menu`, `local_race_setup`, `lobby` (753), `garage_draft` (308), `spline_track_picker`, `kit/*` (theme builder 647, card 638, symbol icons, kerb, shaded labels, heat gauge) | Screens and reusable widgets | Game, Net, Music |
| **View** `view/` | `board.gd` (652) | Race screen controller: hot-seat vs online refresh, dispatch, pass-device overlay, finish overlay, log → banner/SFX | everything |
| | `action_panel.gd` (562), `card_hand`, `play_area`, `gear_gate` (360), `player_sidebar`, `players_hud`, `player_chip`, `reserve_dial`, `pile_stack`, `salvage_overlay`, `event_journal`, `journal_format` (190), `corner_board`, `finish_ring` | Race widgets | engine, CardSymbol, Palette |
| | `track_view.gd` (421), `car.gd` | Board canvas, pan/zoom, car tween by progress diff | painter, bind, decor, ground |
| | `spline_track_painter.gd` (878) | Single painter for board / preview / editor (layered `PaintLayer` nodes) | segmenter, asphalt shader |
| | `spline_track_preview.gd` (203) | Auto-fit preview for pickers/lobby | painter, decor, ground |
| | `spline_track_editor.gd` (3 064) | Track editor | everything track-related |
| | `debug_rules.gd` | Debug scene (excluded from export) | |
| **Assets** | `assets/car.png`, `assets/sfx/*.mp3` (9), `assets/music/coop/*` (stems), `shaders/*` (9), `fonts/` | | |
| **Tests** | `tests/unit/*` (GUT 9.7.1) | rules (core, garage), codec, catalog, music, all track data modules | |

Dependency direction problems (arrows that should not exist):
`rules/track.gd → data/SplineTrackBind → view/SplineTrackPainter` (constants `HALF_WIDTH`, `OUTER_SPOT_ALONG_OFFSET`, `bake_spline`), `rules/track.gd → SplineTrackFile` (disk I/O inside rules), `data/track_decor.gd → shaders + ui/kit icons`, `data/track_ground.gd` owns board z-order constants, `Net → Game` (mutates `Game.engine`, `Game.mode`, `Game.local_player_id` directly).

---

## 2. Game flow and state ownership

```
main_menu ──► local_race_setup ──Game.start_local_race()──► Game.race_scene_path()
     │                                                         ├─ garage_draft.tscn (if Phase GARAGE_*)
     │                                                         └─ board.tscn
     ├──► lobby ──Net.host*/join*──► session ──Net.start_race()──► rpc_start_with_snapshot ──► race_scene_path()
     └──► spline_track_picker ──► spline_track_editor
```

* **State owner:** `Game.engine` (a `HeatGameEngine` RefCounted). Local: the instance created by `Game.start_local_race`. Host: created in `Net.start_race`. Client: **replaced by a fresh decoded instance on every snapshot** (`rpc_apply_snapshot` → `StateCodec.decode`).
* **Local setup:** `local_race_setup._on_start_pressed` calls `Game.start_local_race([], laps, 0, path, options)`, i.e. **hot-seat is hard-wired to 2 players named "Alice"/"Bob"** (`autoload/game.gd:31`). There is no player-count or name UI.
* **Board update loop:**
  * Local: `ActionPanel.action_requested` → `board._dispatch()` → direct engine call → `_handle_local_result` → `_refresh_all()`. Hot-seat privacy uses a "pass device" overlay (`_revealed_seat`).
  * Online: `board._dispatch()` → `Net.submit_action()` → (host applies / client RPCs) → `Net.state_updated` → `board._on_net_state()` → `_track.set_engine(new_engine, snap)` → `_refresh_all()` → `_refresh_online()`.
  * The view decides what to show by polling `engine.phase`, `turn_step`, `pending_actor_ids()`, and builds a string "context key" to decide whether to rebuild the action panel (`board._action_context_key`).
* **Events:** there is no event stream. The view diffs `event_log` with a cursor (`board._append_new_logs`): each new English line is (a) regex-translated to French BBCode by `JournalFormat`, (b) matched by substring in `Sfx.play_for_log_line`, (c) checked by `JournalFormat.is_reveal_line` for the reveal banner. Car animation diffs `progress/spot` between old and new engine (`track_view._start_animations`), so a turn's sub-steps (move, slipstream, blocked step back, spin-out) collapse into one linear tween.
* **Garage flow:** `garage_draft.gd` drives round advancement with a **UI timer** (`create_timer(ROUND_REVEAL_SEC)` → `Net.host_advance_garage_round()` / `engine.advance_garage_round()`): game flow in UI code.
* **Scene changes** are scattered `change_scene_to_file` calls in 7 scripts (main_menu, local_race_setup, lobby, garage_draft, board, picker, editor). `garage_draft` and `board` bounce each other based on `engine.phase`.
* **Rematch (local):** `board._on_rematch` calls `Game.start_local_race(names, laps, 0, track.id)` **without `options`** → garage settings are lost on rematch (bug).

---

## 3. Networking model

**Topology:** ENet listen-server, host is authority (peer 1), 2–6 players (`MAX_CLIENTS := 6`). Two connection modes:
* **Internet (default):** netfox.noray. Host: `Noray.connect_to_host(server, 8890)` → `register_host()` → wait for `oid`/`pid` (5 s) → `register_remote()` (UDP) → `ENetMultiplayerPeer.create_server(Noray.local_port)`. Share code = `"<noray_host>:<oid>"` (`Net.share_code`, parsed by `parse_share_code` with `rfind(":")`). Client: same bootstrap, `connect_nat(oid)`, after 3 s fallback `connect_relay(oid)`; on `on_connect_nat/relay` the client does `PacketHandshake.over_packet_peer` on `Noray.local_port`, then `create_client(addr, port, …, local_port)`. Host side answers with `PacketHandshake.over_enet`. 30 s overall join timeout. Server address remembered in `user://chaleur_settings.cfg`. Docs: `docs/play-online.md` (noray on a NAS: TCP 8890, UDP 8809 + relay range, `NORAY_OID_LENGTH=6`).
* **Direct IP:** `Net.host(port=7777)` + UPnP mapping on a worker thread + public IP via `api.ipify.org` (https then http fallback) + LAN IP listing; `Net.join_and_wait(addr, port)`.
* **Cancellation:** `_session` counter bumped in `leave()`; every `await` checks `_session_alive()`. Reasonable pattern; keep it.

**RPC surface** (all `reliable`):

| RPC | Dir | Purpose |
|---|---|---|
| `rpc_register(name)` | C→H | join lobby; rejects if full or race running (sends `rpc_action_rejected` + disconnects) |
| `rpc_set_ready(bool)` | C→H | ready toggle |
| `rpc_lobby_sync(lobby, track_id, laps, track_document, options)` | H→all | full lobby state, **including the whole track JSON** every time |
| `rpc_start_with_snapshot(snap)` | H→C | start race (per-seat snapshot) |
| `rpc_apply_snapshot(snap)` | H→C | after every accepted action |
| `rpc_request_action(action, payload)` | C→H | intent; host checks `seat in pending_actor_ids()` then calls engine |
| `rpc_action_rejected(msg)` | H→C | shows as `net_error` |
| `rpc_race_aborted(reason)` | H→all | any disconnect mid-race aborts the race |
| `rpc_request_return_to_lobby` / `rpc_goto_lobby` (call_local) | C→H / H→all | anyone can send everybody back to lobby |

Rematch: host only, `request_rematch()` → `start_race()` with kept ready flags.
Seats: assigned at start by sorted peer id (`_assign_seats`); grid order is shuffled by the engine RNG. Seed = unix time.

**Codec** (`state_codec.gd`): full-state dictionary per viewer. Hides other players' `hand` (replaced client-side with fake `speed_1` cards named `hidden_*`), `draw_pile` and `pending_gear`. Track is re-sent each time (spline document + rules fields; rebuilt on decode by re-running segmentation). Measured: **~30–32 KB per snapshot per peer** (6 players, start of race), growing with `event_log`.

**Weaknesses**
1. **Hidden info leaks:** others' `play_area` (face-down played cards before their reveal) is sent unmasked; the viewer's own `draw_pile` is sent **in order** (you can see your next draws); `rng_state` is sent to everyone (future shuffles predictable).
2. **Action dispatch is duplicated** between `Net._apply_action` and `board._dispatch` (already drifted: `ready_garage` exists only in Net; garage screen calls the engine itself).
3. No protocol/version handshake: mismatched builds connect and decode with silent defaults.
4. No reconnection; any disconnect aborts the race; host leaving leaves clients on a dead board ("Partie réseau terminée") with no automatic navigation.
5. Full snapshots + track doc + growing English log on every action; client rebuilds a new engine + re-segments the track every snapshot (CPU work and the reason the view must diff).
6. No structured events across the wire → clients cannot animate sub-steps and SFX relies on log text.
7. Lobby: seat at register = `lobby.size()` (duplicates after a leave, fixed at start only); any client can force everyone back to lobby; errors surface only as status-label text.
8. `Net` is a god object (transport + noray + UPnP + IP discovery + lobby + race orchestration + action routing + French UI strings) and writes `Game.*` directly.
9. Garage round advancement relies on the host's UI timer in `garage_draft.gd`.

**Keep:** the authority model (client intents, host validates through the same engine API, per-viewer redacted snapshots), noray flow and share-code format (users already run a noray server), session-counter cancellation, `parse_share_code`.

---

## 4. Track data pipeline (enough to reuse `tracks/*.json` unchanged)

### 4.1 JSON schema (`version: 1`)

| Field | Type | Meaning / consumer |
|---|---|---|
| `version` | int ≥ 1 | Required (`SplineTrackFile.is_valid_document`). |
| `name` | string | Display name (fallback: file basename). |
| `spline.points[]` | array (≥ 3, required) | Closed loop control points, world units (Limoilou ≈ x 300–1300, y 100–700). Each: `x`, `y` (float), `type` (0 AUTO_SMOOTH, 1 TENSION, 2 FREE), `tension` (0.05–3, used by TENSION only), `in`/`out` `[x,y]` relative handles (FREE only). |
| `segmentation.algorithm` | int | 0 CENTER_UNIFORM, 1 INNER_UNIFORM, 2 ADAPTIVE_INNER. Both shipped tracks: 2. |
| `segmentation.car_length` | float | Minimum inner arc per space (36). |
| `segmentation.target_space_len` | float | Straight step (36). |
| `segmentation.forced_space_count` | int | If > 0, exact space count (Limoilou 69, Orsainville 60). Clamped 8–180. |
| `start_space` | int | **Geometric** space index whose entry frontier is the start/finish line. Play space 0 = this space (Limoilou 4, Orsainville 41). |
| `corners[]` | `{space, speed_limit, outside, offset:[x,y]}` | `space` = **geometric** index of the space *before* the corner line; the corner line is the exit frontier of that space (`space+1`). `speed_limit` = rules limit. `outside` = badge on the outside of the loop (true) or inside. `offset` = badge nudge in world units (cosmetic). |
| `kerbs[]` | `{space, inside, outside}` | Cosmetic red/cream kerbs on the geometric inside/outside edge of a space. |
| `sector_flip_race_line[]` | `{key}` (or bare int) | Sector whose race line (spot 0) is on the **outside** instead of the loop interior. `key` = geometric corner space that precedes the sector; `-1` if the track has no corners. **Affects rules-visible spot placement.** |
| `start_heat`, `start_stress` | int | Engine setup (6 / 3). |
| `default_laps` | int | Preselected laps (clamped 1–6). |
| `ground_theme` | `grass`\|`dirt`\|`sand`\|`snow`\|`rock` | Background shader preset (`TrackGround._preset`). |
| `colors` | object | `asphalt{base, grain_dark, grain_light, grain_locked}`, `race_line`, `centerline`, `start_line`, `corner_line`, `space_edge` (RGBA), `kerbs{a,b}`, `vegetation{a,b}`. RGB arrays 0–1. If `grain_locked`, dark/light are recomputed from base (`darkened(0.14)`, `lightened(0.055)`), ignoring stored values. Legacy flat `asphalt_color*` keys are still read. |
| `decorations[]` | `{type, position:[x,y], seed, rotation, scale, size?}` | `tree`/`rock`/`bleachers`. World coords; `rotation` in radians; `scale` 0.25–3 (ignored for bleachers); `seed` (uint32) drives all procedural shape params; bleachers use `size:[w,d]` (w 28–480, d snapped to tiers of 7, 1–14 tiers). Cosmetic. |

### 4.2 Derivation (rules-relevant; must be ported bit-for-bit)

1. `TrackSpline.from_dict` → `to_curve2d()`: each point gets handles: FREE = stored; AUTO_SMOOTH = tension 1; TENSION = `(next - prev) * tension / 6` symmetric. First point re-appended to close (Godot 4.7 has no closed Curve2D).
2. `TrackSegmenter.segment(spline, params)` with **fixed, non-JSON params**: `road_half_width = 28` (`SplineTrackPainter.HALF_WIDTH`), `spot_inset = 0.45`, `bake_interval = 4.0`, `min_spaces 8`, `max_spaces 180`.
   * `_build_samples`: `Curve2D.get_baked_points()` at 4 → dedupe (< 0.5 px) → winding by shoelace decides the "inside" normal once for the loop → samples `{pos, tangent, inside, cum}` + closing sample.
   * Offsets by algorithm; ADAPTIVE_INNER: steps from local curvature (`car_length * R/(R-inset)`, clamped 0.75–3.5 × straight), normalized, resampled to `forced_space_count`, then blended 65 % adaptive / 35 % uniform.
   * Frontier i at offset i: `center, tangent, inside_normal, offset`. Space i spans frontier i → i+1.
   * Verified now: Limoilou → 69 spaces, length 2646.96, first offsets `0, 37.97, 75.48, 112.96, 150.58`; Orsainville → 60 spaces, length 2269.83, `0, 40.29, 85.22, 124.73, 160.56`. **Use these as golden tests in the rewrite.** Geometry depends on Godot's `Curve2D` baking, so stay on Godot's Curve2D (or verify these numbers).
3. `SplineTrackBind.to_heat_track(laps)`: `space_count = n`, `spots = [2]*n`, corners → `HeatCorner(from_space = geom_to_play(space), speed_limit, id = "c<play>")` where `geom_to_play(g) = (g - start_space) mod n`. Engine crosses a corner when stepping from `from_space` to the next space. `start_behind_finish_line = true`, `start_max_per_space = 2`, start heat/stress from doc. Play corners: Limoilou `[11:7, 32:3, 48:3, 56:2]`; Orsainville `[19:2, 26:4, 38:3, 46:4, 11:5]` (list order is geometric, not sorted by play index).
4. **Sectors** (implicit, not stored): for corners sorted by geometric index, sector = spaces `(c+1) … next_c` inclusive (wraps). Flip key = `c`. Implemented 3 times (bind, preview, editor).
5. **Spots / car poses** (`space_slot_poses`): at mid-arc of the space, `±28*0.45 = ±12.6` along the inside normal; index 0 = race line = loop-interior side unless the sector is flipped; the outer spot is pulled back 4 units along heading (`OUTER_SPOT_ALONG_OFFSET`). `sample_at(progress: float, spot: float)` lerps between consecutive spaces for tweening.
6. **Start grid:** engine shuffles grid order with the race RNG; rank r → `progress = -(r/2 + 1)`, `spot = r % 2` (i.e. play spaces n-1, n-2, … behind the line). The painter draws `START_GRID_SPACES = 5` rows of markers behind `start_space` on the race-line side.

### 4.3 Painting (`SplineTrackPainter.draw`)

Layered child `PaintLayer` nodes under a `PaintRoot` (pan = node position, zoom baked into geometry for crisp AA): `under` (pale race-line lip + dark outer lip) → `asphalt` (polyline band of `baked` at 8 px, asphalt grain shader with base/dark/light colors) → `over` (striped kerbs per kerb flags, `after_asphalt` callback, centerline, space separators; start line at frontier `start_space`, green corner lines at frontier `corner+1`, optional space numbers, start-grid markers) → `top` (`after_road` callback: decorations, debug) → `badges` (white disc + ring + speed limit at `frontier ± (28+18)` + `offset`). Presets: `game_options`, `preview_options`, `editor_roadmap_options`. Ground: shader `ColorRect` behind (`TrackGround.attach`) + cloud shadows overlay (z 100), badges at z 101. Decorations: per-item `draw_*` + MultiMesh dot shaders (foliage, trunks, crowd).

Issues: `track_view._draw` re-parses colors and re-bakes the spline every redraw; the painter is static functions with Callables (hard to animate or theme).

---

## 5. Track editor (`view/spline_track_editor.gd`, 3 064 lines, 194 funcs, 6 modes)

Modes: TRACE (add/insert/remove points, point type cycle, handle/tension drag), SPACES (algorithm radio, auto vs fixed count, space length, set start, set corner + speed + side + badge drag, kerb toggles), SECTORS (race-line flip per sector), DECOR (select/marquee/group move/rotate/resize bleachers, place tree/rock/bleachers with seeded ghost), COLORS (all `colors` fields + grain lock), SETTINGS (name, start heat/stress, default laps, ground theme, "built-in" save to `res://tracks` in debug builds). Pan/zoom/fit, preview cars on the grid. Saves through `SplineTrackFile`.

Verdict: it is the only way the two shipped tracks were made and it is functional, but it is one monolithic script that duplicates bind/preview logic (sectors, corner badges, constants, pan/zoom). **Not worth porting for v2 launch.** Treat it as a dev tool: keep the old project available to author tracks (the JSON format stays the same), and only later rebuild a slimmer editor on top of the new track module (split by mode, shared `TrackModel`). Note it is shipped in release builds (the export filter excludes a stale `view/track_editor.*` path, not `spline_track_editor`).

---

## 6. Code quality issues

**God objects**
* `view/spline_track_editor.gd` (3 064), `rules/game_engine.gd` (1 111; all phases, garage and turn steps in one class), `net/net.gd` (1 019), `data/track_decor.gd` (917; data + rendering + editor gizmos + icon rasterizing), `view/spline_track_painter.gd` (878), `ui/lobby.gd` (753), `view/board.gd` (652), `ui/kit/theme_builder.gd` (647), `view/action_panel.gd` (562).

**Coupling / layering**
* Rules depend on data/view and disk: `HeatTrack.spline_bind`, `HeatTrack.catalog/from_id` (`rules/track.gd:111-150`); `SplineTrackBind` uses `SplineTrackPainter` constants (`data/spline_track_bind.gd:18,79,218`).
* `Net` writes `Game.engine/mode/local_player_id`; `Game.start_local_race` and `Net.start_race` duplicate engine construction.
* Presentation keyed on English log strings: `Sfx.play_for_log_line` (`autoload/sfx.gd:47`), `JournalFormat` (regex translations, `view/journal_format.gd`), reveal banner. Any wording change in the engine silently breaks SFX/journal.
* Game flow in UI: garage round timer (`ui/garage_draft.gd:242-265`); scene routing spread over 7 scripts.
* Global side effects: `Sfx` hooks all buttons; `TooltipFollow` walks the tree every frame (`autoload/tooltip_follow.gd:12`).

**Duplicated logic**
* Action dispatch: `view/board.gd:330` vs `net/net.gd:_apply_action`.
* Document parsing of corners/kerbs/flips: `SplineTrackBind.from_document`, `SplineTrackPreview.set_from_document`, editor `_load_from_path`. **The preview copy ignores `forced_space_count`**: Orsainville previews with 58 spaces instead of 60, so corner/start lines are drawn on the wrong frontiers in the picker and lobby (verified).
* Sector/flip computation ×3; corner badge placement (painter vs editor); pan/zoom/fit (track_view vs editor); `bake_spline`/`unique_loop_points` vs `TrackSpline.baked_points`/`TrackSegmenter._unique_loop`; settings file `user://chaleur_settings.cfg` written separately by `lobby.gd` and `music.gd`.

**Bugs / gaps found while auditing**
* Hot-seat hard-coded to 2 players "Alice"/"Bob" (`autoload/game.gd:31`, `ui/local_race_setup.gd:114`).
* Local rematch drops `RaceOptions` (`view/board.gd:612`).
* Codec leaks (others' play area, own draw order, RNG state). See §3.
* Hidden hands decoded as fake `speed_1` cards, so any UI that inspects them is wrong.
* Slipstream eligibility mixes "same space" and "exactly 1 ahead" with dead `<= 2` code (`rules/game_engine.gd:896-914`); the rules audit should verify it.

**Naming / misc**
* Mixed languages: code in English, comments half French, engine log English, UI French; enum names in French UI tables (`ALGO_NAMES`, `TYPE_NAMES`).
* Untyped `Dictionary` everywhere for corners/kerbs/poses/samples (`{pos, heading}`, `{speed_limit, outside, offset}`); `Array # Array[Frontier]`.
* Geometric vs play indices both stored as `int` "space" (easy to mix up; JSON = geometric, engine = play).

**Testing / CI**
* Untested: `net.gd`, lobby, board, action panel, garage UI flow, journal/Sfx mapping, codec redaction rules (only round-trip tests).
* CI (`.github/workflows/release.yml`) only exports Linux/Windows/AppImage on `v*` tags; **tests are not run in CI**.

---

## 7. Reuse recommendation

| Module | Decision | Reasoning |
|---|---|---|
| `tracks/*.json` | **Reuse as-is** | The format is well defined (§4.1); keep `version: 1` reading. Add golden tests (space count, first offsets, play corners). |
| `data/track_spline.gd` | **Reuse as-is** (move to `track/`) | Small, tested, geometry must stay identical. |
| `data/track_segmenter.gd` | **Reuse as-is** (maybe type the Dictionaries) | Space positions and corner indices depend on its exact maths and on Godot Curve2D baking. Change nothing numerical. |
| `data/spline_track_bind.gd` | **Port with cleanup** | Keep the maths (play↔geom, sectors/flip, slot poses, `sample_at`). Move constants (`HALF_WIDTH=28`, inset 0.45, outer offset 4) into a track-geometry const file; remove the dependency on the painter; one shared document parser (fixes the preview bug). |
| `data/spline_track_file.gd` | **Port with cleanup** | Fine I/O; drop the editor-pending static. Keep `res://tracks` + `user://tracks`. |
| `data/track_colors.gd`, `track_asphalt.gd` | **Reuse as-is** / merge | Exact JSON semantics (grain lock). Could become one `TrackStyle` resource. |
| `data/track_ground.gd` | **Port with cleanup** | Keep theme ids/presets and shader; move z-index constants out. |
| `data/track_decor.gd` | **Port with cleanup** (split) | Keep `parse_item/to_document/params_for` (seeded shapes must match); split rendering and editor gizmos into separate files. |
| `view/spline_track_painter.gd` | **Rewrite** (reusing algorithms) | New visuals and animation layers wanted; reuse frontier/line/badge placement formulas from §4.3. |
| `view/spline_track_preview.gd` | **Rewrite** on the shared parser | Small, and currently buggy. |
| `view/spline_track_editor.gd` | **Drop for v1 of the rewrite** (keep using the old project as an authoring tool) | 3k-line monolith; the JSON format is the contract. Rebuild later, split by mode. |
| `rules/*` (engine, player, cards, upgrades) | **Port with cleanup** (other audits decide on the rules) | Rules must stay identical. Split the engine by phase, emit typed events, remove track file I/O and the `spline_bind` field from rules. Keep the action API and `ActionResult`. |
| `rules/track.gd`, `heat_corner.gd` | **Port with cleanup** | Keep the semantics (`from_space`, progress, finish, landmarks); remove the catalog/I/O and the view coupling. |
| `data/card_*`, `cards/*.tres`, garage manifests | **Reuse** (content) / port code | Card data is content; check against the rules audit. |
| `net/net.gd` | **Rewrite** | Split into `Transport` (ENet/noray/direct), `Lobby`, `MatchHost/MatchClient`. Keep the noray bootstrap, share-code format, session-counter cancellation and UPnP worker. Add a version handshake, seat stability, reconnect-or-graceful-exit, host-only lobby return. |
| `net/state_codec.gd` | **Rewrite** | Proper redaction (others' play area, own draw order, RNG), track sent once (id + hash/doc at start), event batches instead of only full snapshots (keep full snapshot for join/resync). |
| `addons/netfox.noray` (+ internals) | **Reuse as-is** | Works with the existing noray server. |
| `addons/gut` | **Reuse as-is** | Run in CI. |
| `autoload/game.gd` | **Rewrite** | Replace with a `Session`/`MatchController` that owns the engine for both local and online, runs the single action dispatcher, and emits events to the view. Configurable hot-seat players. |
| `autoload/music.gd` + `audio/*` + stems | **Port with cleanup** | Solid, recent design (semantic contexts, synced stems); hook it to typed events instead of polling; shared Settings service. |
| `autoload/sfx.gd` | **Rewrite** | Drive it from typed events; drop log-string matching; explicit UI click sounds (or keep the hook only if wanted). |
| `autoload/tooltip_follow.gd` | **Drop / rewrite** | Per-frame tree walk; use a custom tooltip control. |
| `autoload/ui_theme.gd`, `ui/kit/theme_builder.gd`, kit widgets | **Port selectively** | Palette and brand (Palette, ShadedLabel, chrome/flame shaders, card visuals) are reusable ideas; the new visual direction decides. |
| `ui/lobby.gd`, `main_menu`, `local_race_setup`, `garage_draft`, picker | **Rewrite** | New UX; flows tangled with Net and timers. |
| `view/board.gd`, `action_panel`, `card_hand`, `play_area`, `gear_gate`, HUDs, overlays | **Rewrite** | The main UX goal (clear turn structure) needs an event-driven, step-by-step presentation; current code diffs snapshots and context keys. |
| `view/journal_format.gd` | **Drop** | Replace with events → localized text. |
| `view/track_view.gd`, `car.gd` | **Rewrite** | Keep the pan/zoom/fit math; animate per-step along `sample_at`. |
| `shaders/*` | **Reuse as candidates** | Asphalt grain, ground, cloud shadows and dot shaders are standalone; re-evaluate visually. |
| `assets/sfx`, `assets/music`, `car.png` | **Reuse as placeholders** | Check licences (`assets/music/SOURCES.md`). |
| `export_presets.cfg`, `.github/workflows/release.yml` | **Port with cleanup** | Same Linux/Windows/AppImage pipeline; add a test job on push/PR; fix the export exclude filter; rename paths. |
| `tests/unit/*` | **Port** the track/codec/rules tests as the regression baseline | Especially `test_core_rules`, `test_garage_*`, and all track tests (they pin the geometry). |
| `docs/play-online.md` | **Reuse** (update) | Still describes the user-facing noray flow. |
