# Chaleur v2 — Design & contracts

Ground-up rewrite of `/home/david/code/heat` (v1). Same board-game rules (Heat: Pedal to the Metal, core + Garage module), better everything else. **Read this file before touching code.** Audits of v1 live in `docs/audit/` (`rules-core.md` and `rules-garage.md` are the rules spec; `ux.md`, `architecture.md`, `av.md` explain what v1 got wrong).

## 0. Ground rules

- Godot **4.7.2**, GDScript, GL Compatibility renderer. Project in `game/`. Base viewport 1280×720, `canvas_items` stretch, `expand` aspect (UI must hold from 1280×720 up to 2560×1440 and ultrawide).
- **Always run Godot through `tools/godot.sh`** (only imports are serialized, so runs can be parallel; silent). Off-screen renders: `tools/shot.sh`; jump to a race moment: `--scenario=<name>` (see `game/session/scenarios/README.md`). Tests: `tools/test.sh [subdir]` (GUT 9.7.1, tests in `game/tests/unit/<area>/test_*.gd`).
- Static typing everywhere (`var x: int`, typed arrays, return types). No untyped `Dictionary` soup across module boundaries except the documented wire formats (commands/events/snapshots), which are dictionaries **by design** (serializable, network-safe) and whose keys are documented here.
- Code, identifiers, comments: English. **All player-facing text: French (Québec-friendly, but standard French terms).** No English or internal ids ever reach the screen. Player-facing strings live in `ui/text/` (see §6) — never hard-code French in core.
- Layering (arrows = "may depend on"): `presentation, ui → session → core, track`; `net → session, core`; `audio` standalone (listens to events), except that `track/` reads `audio/music_catalog.gd` (pure constants: which songs exist, a track's default song; §16). **`core/` depends on nothing but itself** (no Node, no scene tree, no disk I/O, no `track/`). `track/` geometry depends on nothing in core except producing a `RaceTrack` (core type).
- Files ≤ 250 lines (wave 5); split by responsibility (e.g. a base script + `extends "res://…"`). No god objects. Exceptions are listed in §13.
- `project.godot` autoloads are fixed (Settings, Look, Sfx, Music, Session, Router, Net, Noray, PacketHandshake). Don't add autoloads without updating this doc.
- Don't modify `/home/david/code/heat` (read-only reference). Port code from it when the audits say "reuse"/"port".

## 1. Glossary (FR UI ↔ rules term ↔ code)

| UI (French) | Rules (EN) | Code |
|---|---|---|
| Manche | Round | `round` |
| Tour de piste | Lap | `lap` |
| Rapport (1–4) | Gear | `gear` |
| Carte Vitesse | Speed card | `CardKind.SPEED` |
| Chaleur | Heat | `CardKind.HEAT`, `engine` pile |
| Moteur | Engine (Heat stock) | `engine` |
| Stress | Stress | `CardKind.STRESS` |
| Amélioration | Upgrade | `CardKind.UPGRADE` |
| Pioche / Défausse / Main | Draw deck / Discard / Hand | `deck`, `discard`, `hand` |
| Cartes jouées | Play area | `play` |
| Planification (étapes 1-2) | Shift gears + Play cards | phase `PLAN` |
| Révélation & déplacement | Reveal & Move | step `REVEAL` |
| Adrénaline | Adrenaline | step `ADRENALINE` |
| Réaction | React | step `REACT` |
| Boost | Boost | `boost` |
| Refroidissement | Cooldown | `cooldown` |
| Aspiration | Slipstream | step `SLIPSTREAM` |
| Virage, limite de vitesse | Corner, speed limit | `corner`, `limit` |
| Tête-à-queue | Spin out | `spin_out` |
| Bloqué | Blocked | `blocked` |
| Main encombrée | Cluttered hand | `cluttered` |
| Défausse (étape) | Discard step | step `DISCARD` |
| Pioche (étape) | Replenish | step `REPLENISH` |
| Ligne d'arrivée / Podium | Finish line / Hall of Fame | `finished`, `rank` |
| Garage, repêchage | Garage module, draft | phase `DRAFT` |
| Ligne de course | Race line (spot 0) | `spot == 0` |

## 2. Rules decisions (binding)

The rules are those of the PDFs as specified in `docs/audit/rules-core.md` and `docs/audit/rules-garage.md`. **Fix every discrepancy listed there** (v1 bugs), with these explicit decisions where the PDF is silent:

1. Steps 1+2 are submitted together as one secret **plan** per player (`plan` command: gear + cards). Gears and cards are revealed when all plans are in (gear changes are announced at "plans revealed"; cards are revealed one player at a time at their step 3). A player may `unplan` until the last plan is submitted.
2. Turn order frozen at the start of step 3 from positions (progress desc, spot asc).
3. Corner and finish crossings are **recorded as they happen** (each move appends crossings with the corner id and the progress index) and resolved at step 7; a crossing is voided if blocking/spin-out puts the car back before that line. A car is marked finished at the end of its turn only if it is still past the line after step 7. Corners beyond the finish line (on the final lap) are ignored; corners before it are still checked.
4. Slipstream: eligible if, after React, another car **still on the board** (incl. cars that finished this round, excl. Hall-of-Fame cars from earlier rounds) is in the same space (other spot) or exactly one space ahead (lap-agnostic, compare `space_of(progress)`). Not allowed if the car already crossed the finish line or if +2 would cross it on the final lap. Slipstream-boost symbols are optional: the player chooses +2 or +2+boost (see §10).
5. Cars in the Hall of Fame (finished in a previous round) are removed from the board and occupy no spots.
6. Blocked behind a corner line → that crossing is voided (not checked).
7. Stress reserve = 37 − (start_stress × players), minimum 0; if empty, spin-out takes what's left (emit event with actual count).
8. Boost requires ≥1 Heat in engine **and** at least one Speed card available in deck+discard; otherwise not allowed (reason key). Heat is paid only if the flip can succeed.
9. Deck + discard both empty → draw fewer cards; Stress resolves to 0 (event says so).
10. Optional handicap per player (−1/−2 Heat at setup) is a setup option.
11. Garage: implement D1–D9 fixes from `rules-garage.md`. Accelerate (user-confirmed reading): only **"+" symbols** count — the "+" printed on upgrades, Stress cards and Boost (each reveals an extra card). Using an Accelerate icon is optional, done in React at the moment the player chooses (`use_symbol`), adds +1 Speed for every "+" used **so far** this turn and moves the car immediately; later "+" do not add to it. Each icon is used once. **Every non-mandatory symbol is a player decision, never automatic** (Cooldown, Salvage, Reduce Stress, Refresh — off until chosen —, Direct Play, Accelerate, each Slipstream boost symbol); mandatory: "+", Heat, Scrap, Adjust Speed Limit.
12. Heat costs on upgrades are settled before the move (v1 behaviour, D10), multi-value speeds chosen before the move (D11).
    Scrap is resolved automatically at reveal, after the "+" flips and before the move and React (D7). Accepted simplification: the advanced rules let the player order React symbols freely.
13. Solo race (1 car) is allowed (gets adrenaline). Max 6 cars.

## 3. Core rules engine (`game/core/`)

Pure `RefCounted` code, deterministic given the seed. Everything serializable to `Dictionary` (JSON-safe: ints, floats, strings, bools, arrays, dicts) and back.

### 3.1 Types (suggested split; names binding where marked ★)
- ★`RaceConfig` — players `[{name, handicap:int}]`, `laps`, `seed`, `garage:{enabled, regular:bool, advanced:bool, quick_start:bool}`. `to_dict/from_dict`.
- ★`RaceTrack` — rules view of a track: `id`, `name`, `space_count`, `spots: PackedInt32Array` (per space, usually 2), `corners: Array[CornerDef]` (★`CornerDef`: `id:int` (play space index of the space *before* the line), `number:int` (1-based in lap order from the start line), `limit:int`), `laps`, `start_heat`, `start_stress`, grid rules (`grid_per_space = 2`, grid behind the line at progress −1, −2…). Helpers: `space_of(progress)`, `lap_of(progress)`, `finish_progress()`, `corner_between(from_progress, to_progress) -> Array` etc. Built by `track/` from JSON, or by tests directly (`RaceTrack.simple(space_count, corners, laps)`).
- ★`CardDb` — static catalog of card definitions (speed values/options, kind, discardable, symbols array of `{kind, amount}`, French title key). Port the content of v1 `data/cards/*.tres` and `data/cards/garage/*.tres` (48 garage designs, 2 copies in advanced pool…) into a single typed GDScript table or `.tres` resources — engine-agent's choice, but **no Node/scene dependency**.
- ★Card wire format (events/snapshots/UI): `{"id": "p2_c07", "def": "speed_3", "kind": "speed"|"heat"|"stress"|"upgrade"|"starter", "speed": int or -1, "speeds": [ints] (multi-value), "symbols": [{"kind": <symbol>, "amount": int}], "discardable": bool, "title": <def id for Txt.card_title>}`. Symbol kind strings (binding): `plus`, `heat`, `scrap`, `adjust_limit`, `salvage`, `cooldown`, `slipstream`, `reduce_stress`, `refresh`, `direct_play`, `accelerate`. Mandatory: `plus`, `heat`, `scrap`, `adjust_limit`. `CardDb.face(def) -> Dictionary` returns this dict without `id`.
- `Card` instance: `{id:String (unique per race, e.g. "p2_c07"), def:StringName}` plus transient `chosen_speed`.
- `PlayerState`, `RaceState` (all mutable race state), `Pile` helpers.
- ★`RaceEngine` — the only entry point:

```gdscript
static func create(config: RaceConfig, track: RaceTrack) -> RaceEngine
func submit(player: int, cmd: Dictionary) -> CmdResult      # mutates; returns events
func check(player: int, cmd: Dictionary) -> CmdResult       # dry run, no mutation, no events
func options(player: int) -> Dictionary                      # what this player can do now (see 3.4)
func pending_players() -> Array[int]                         # who the game is waiting on
func snapshot(viewer: int) -> Dictionary                     # redacted state (viewer -1 = omniscient)
static func from_snapshot(d: Dictionary) -> RaceEngine       # omniscient snapshots only (save/load)
func preview_move(player: int, extra_speed: int) -> Dictionary  # for UI hints (3.5)
```
★`CmdResult`: `ok: bool`, `reason: StringName` (stable key, e.g. `&"not_your_turn"`, `&"need_heat"`), `reason_args: Dictionary`, `events: Array[Dictionary]`.

### 3.2 Phases and steps
`phase`: `DRAFT` (garage draft rounds) → `GARAGE_REVIEW` → `PLAN` → `RESOLVE` → (back to `PLAN` for next round) … → `FINISHED`.
During `RESOLVE`, `active_player` and `step` ∈ `REVEAL, ADRENALINE, REACT, SLIPSTREAM, CORNER, DISCARD, REPLENISH` (+ sub-state for mandatory upgrade costs / speed choice inside REVEAL when needed: `REVEAL_COSTS`, `REVEAL_CHOICE`). The engine advances automatically through steps that need no input and **emits a `step` event for every step of every turn, including skipped ones with a reason**, so the UI can render a faithful 9-step tracker.

### 3.3 Commands (player → engine), `{"type": <String>, ...}`
| type | fields | when |
|---|---|---|
| `draft_pick` | `card:String` | DRAFT, your pick |
| `garage_ready` | – | GARAGE_REVIEW |
| `plan` | `gear:int`, `cards:Array[String]` | PLAN (cluttered hand: all playable + Heat fillers, engine validates) |
| `unplan` | – | PLAN, before everyone submitted |
| `pay_cost` | `card:String`, `symbol:int` | REVEAL_COSTS (mandatory Heat on upgrades) |
| `choose_speed` | `card:String`, `speed:int` | REVEAL_CHOICE |
| `cooldown` | – | REACT (also allowed in REVEAL_COSTS) |
| `boost` | – | REACT |
| `adrenaline` | – | REACT |
| `use_symbol` | `card:String`, `symbol:int`, `args:Dictionary` | REACT (garage symbols: salvage picks, reduce stress card, refresh toggle…) |
| `direct_play` | `card:String`, `speed:int` | REACT |
| ~~`set_accelerate`~~ | removed in wave 1 (Accelerate is `use_symbol`, §10) | – |
| `end_react` | – | REACT (refused with reason if mandatory items unresolved) |
| `slipstream` | `use:bool`, `boost?:int` (one of `boost_choices`; missing/false = plain +2, true = largest boost) | SLIPSTREAM |
| `discard` | `cards:Array[String]` (may be empty) | DISCARD |

### 3.4 `options(player)` — UI never re-implements rules
Returns e.g. `{"phase":"PLAN", "step":"", "actions": {"boost": {"ok":false, "reason":"no_heat"}, "cooldown": {"ok":true, "left":2, "max":3}, ...}, "plan": {"gears":[{"gear":1,"ok":true,"cost":0},...], "cards_required_by_gear": {...}, "cluttered": false, "playable": [...ids]}, "discardable":[ids], "mandatory_left": [...], ...}`. Exact shape documented in `core/README.md` by the engine author; every disabled action carries a `reason` key.

### 3.5 Previews
`preview_move(player, extra)` returns where the car would land with current speed (+extra), corners crossed `[{corner_number, limit, speed, excess}]`, heat it would cost, and whether it spins out. Used by the Plan screen (speed range given Stress uncertainty is computed by the UI as min/max over unknown Stress = 1..4) and by Slipstream ghost car.

### 3.6 Events (engine → everyone), `{"type": <String>, ...}`
Every state change is described by an event, in order. Events carry enough data to animate **without reading the final state**. Field `p` = player id. Positions are `{"progress":int, "spot":int}`.

| type | fields |
|---|---|
| `race_started` | `order:[p…]` (grid), `positions` |
| `draft_round` / `draft_pick` / `draft_done` | round, market cards, picker, card |
| `round_started` | `round`, `order` (turn order this round — known after plans; also re-sent in `plans_revealed`) |
| `plan_submitted` / `plan_withdrawn` | `p` |
| `plans_revealed` | `gears: {p: {from, to, heat_paid}}`, `order`, `adrenaline: [p…]` |
| `turn_started` | `p`, `index`, `count` |
| `step` | `p`, `step`, `status: "active"/"skipped"/"done"`, `reason` (if skipped) |
| `cards_revealed` | `p`, `cards:[Card dict w/ def]` |
| `flip` | `p`, `cause:"stress"/"boost"/"plus"/"fallback"`, `source:String` (card id), `discarded:[cards]`, `result:card or null`, `reshuffled:bool` |
| `speed_chosen` | `p`, `card`, `speed` |
| `cost_paid` | `p`, `card`, `amount` / `cost_fallback` `p`,`card`,`replacement` |
| `speed_total` | `p`, `speed`, `parts:[{source, value}]` |
| `move` | `p`, `from`, `to`, `path:[progress…]`, `cause:"reveal"/"boost"/"adrenaline"/"slipstream"/"direct_play"/"accelerate"/"spin_out"` |
| `blocked` | `p`, `wanted:{progress,spot}`, `landed:{progress,spot}` |
| `heat_paid` | `p`, `amount`, `cause:"shift"/"boost"/"corner"/"upgrade"` |
| `cooldown` | `p`, `amount` |
| `adrenaline_used` | `p` |
| `symbol_used` | `p`, `card`, `symbol`, `kind`, details |
| `slipstream` | `p`, `used:bool` |
| `corner` | `p`, `corner_number`, `limit`, `speed`, `excess`, `heat_paid`, `ok:bool` |
| `spin_out` | `p`, `corner_number`, `back_to`, `stress:int`, `gear_before` |
| `cluttered` | `p` |
| `discard` | `p`, `cards` (public: discarded cards are face up) |
| `draw` | `p`, `count`, `cards` (**private**), `reshuffled:bool` |
| `gear_set` | `p`, `gear`, `cause` (spin-out, cluttered) |
| `lap` | `p`, `lap` |
| `finish_crossed` | `p` |
| `ranks` | `ranks:[{p, rank}]` (end of round) |
| `race_finished` | `ranking:[p…]` |

**Visibility:** an event may carry `"private_to": p`. `RaceEngine.redact(events, viewer)` (static) returns the viewer's version: private fields (`cards` in `draw`, hand contents, deck order) are stripped for others, keeping counts. Cards in `flip`, `cards_revealed`, `discard` are public. A plan's content is secret until `plans_revealed` (gear) / `cards_revealed`.

### 3.7 Snapshot (viewer-redacted)
`snapshot(viewer)`: config, track id, phase/step/active, round, players (public: name, gear, progress, spot, lap, finished, rank, engine count, hand count, deck count, discard count + top card, play area **only once revealed**, planned flag, stats), viewer's own hand (with ids/defs), garage market/picks. Never: others' hands, any deck order, RNG state. Omniscient `snapshot(-1)` includes everything for save/load (`from_snapshot`).

### 3.8 Bots (`core/bot/`)
`BotDriver.decide(engine, player) -> Dictionary` (a command) using only `options()`/`preview_move()`/own snapshot info. Heuristic: choose gear/cards to reach corners at or under limit (+heat budget), boost when safe, cooldown always when possible, slipstream when it doesn't cause unaffordable corners, discard low cards when high gear planned, draft by simple card value. Three difficulty levels are a bonus. Must never deadlock: tests run 200 full bot races (2–6 players, both tracks, garage on/off) asserting termination and invariants (card conservation per player, Heat count conservation, no illegal positions, ranks 1..N).

## 4. Track module (`game/track/`)
Port v1 geometry bit-for-bit (see `docs/audit/architecture.md` §4): `TrackSpline`, `TrackSegmenter`, binding, file I/O, colors, ground, decor params. Tracks are `game/assets/tracks/*.json` (format v1, unchanged). Golden tests: Limoilou 69 spaces, length 2646.96, first offsets `0, 37.97, 75.48, 112.96, 150.58`, play corners `[11:7, 32:3, 48:3, 56:2]`; Orsainville 60 spaces, length 2269.83, offsets `0, 40.29, 85.22, 124.73, 160.56`, corners `[19:2, 26:4, 38:3, 46:4, 11:5]`.
★API: `TrackLibrary.list() -> Array[TrackInfo]` (`id`, `name`, `default_laps`, `space_count`, `corner_count`), `TrackLibrary.load(id) -> TrackModel`. `TrackModel`: `to_race_track(laps) -> RaceTrack`; geometry: `space_center(space) / pose(progress: float, spot: float) -> Transform2D` (continuous, for tweening along the path), `corner_line(corner_id) -> {a,b}`, `start_line()`, `bounds() -> Rect2`, style data (colors, ground theme, decorations).

## 5. Presentation

### 5.1 Session (`session/session.gd`, autoload `Session`)
Owns the current match for **both** local and online play; the UI talks only to `Session`.
- `start_local(config: RaceConfig, track_id: String, seats: Array[SeatInfo])`; `SeatInfo`: `name`, `color_index`, `kind` (`HUMAN`, `BOT`, `REMOTE`), `bot_level`.
- `submit(player, cmd) -> CmdResult` (local: engine; client: send to host and wait).
- Signals: `events_published(events: Array)` (already redacted for this device's viewer set), `snapshot_changed(snap)`, `match_ended`.
- `view_snapshot(viewer)`, `local_humans() -> Array[int]`, `options(player)`, `preview_move(...)`.
- Drives bots (with small human-readable delays handled by presentation, not by sleeping in core).
- Save/resume of a local race (`user://saves/current.json`, omniscient snapshot + seats).
- `Settings` autoload: volumes (master/music/sfx/ui), animation speed (`1.0`, `1.6`, `instant`), fullscreen, last player names/colors, noray server, show hints. Stored in `user://settings.cfg`.

### 5.2 Turn structure UX (the core of the rewrite)
- **Round flow**: `PLAN` (secret, simultaneous) → `RESOLVE` (public, one car at a time, 9-step tracker) → next round.
- **Step tracker** (top bar, always visible): `1 Rapport · 2 Cartes · 3 Révélation · 4 Adrénaline · 5 Réaction · 6 Aspiration · 7 Virage · 8 Défausse · 9 Pioche`. During PLAN, 1–2 active; during RESOLVE, the active player's colour/name is shown with the steps; current step pulses, completed steps get a check, skipped steps are greyed with a tooltip/short reason ("Aucune voiture devant"). Plus "Manche 4 · Tour 2/3".
- **Plan screen** (per human; handoff screen first when ≥2 local humans): gear shifter + hand in one place. Live summary: "Rapport 3 → 3 cartes", heat cost of double shift, selected speed sum (with "+ Stress ?" range), projected landing (ghost car) and next corners with limits and heat cost estimate. "Valider" button with explicit reason when disabled. Bots and remote players show "a planifié ✓" in the standings.
- **Resolve**: camera follows the active car. Turn banner "Tour de Léa — 1er à jouer". Director plays the events (5.3). When the active seat is a local human and input is needed, the Action panel shows a **checklist** of available actions (labelled buttons with icons, mandatory ones flagged, disabled ones with reason text) and a single primary button ("Terminer la réaction", "Prendre l'aspiration (+2)" / "Non merci", "Défausser 2 cartes" / "Garder ma main"). With ≥2 local humans, the hand is covered by "Main de Léa — afficher" until tapped (no full-screen handoff in RESOLVE).
- **Explain everything**: each consequence is shown where it happens (card flips in a public "Cartes jouées" strip, corner badge pops "Limite 3 · Vitesse 6 → −3 Chaleur", heat cards fly engine→discard, spin-out banner + car spin + stress cards fly to hand + gear slams to 1, blocked bump + "Bloqué"), and a running **journal** (French sentences, colour-coded, grouped by turn) is available in a side drawer.
- **Help**: "?" button opens the rules page for the current step; a "Comment jouer" screen in the main menu; contextual first-time hints (toggle in settings).

### 5.3 Director (`presentation/race/director.gd`)
Queue of events → sequence of animation "beats" (async, awaitable). Each beat: visual action + optional caption + SFX cue. Input is locked while beats play; `Settings.anim_speed` scales durations; a "skip" key/button fast-forwards. Snapshot is applied to HUD widgets when the queue drains (widgets also update incrementally from events). Identical code path for local and online (online receives events over the wire).

### 5.4 Layout @1280×720
Top bar 52px (round/lap, step tracker, menu/help/journal buttons). Left standings column ~230px (race order: colour car icon, name, gear badge, engine heat, lap, status ✓/▶/🏁). Center: board (track) with follow camera, zoom in/out, recentre. Bottom cockpit ~200px: left = gear shifter + engine/deck/discard counters; center = hand (cards ~104×148, fully visible); right = action panel (title, 2-line instruction, buttons). Public "Cartes jouées" strip overlays the bottom of the board for the active player. Overlays/modals use shared kit components.

### 5.5 Visual direction
Keep v1 identity (see `docs/audit/av.md`): palette asphalt/cardboard/race red/fuel blue/mustard, Archivo Black (titles/numbers) + Barlow Condensed (UI text), kerb motif, procedural track with shaders (the board itself is now a printed board-game board, see §15). Upgrade: player colours distinct from semantic colours (Chaleur = orange-red, Refroidissement = cyan, Stress = violet, warnings = mustard), large readable type (min 14px at 720p), cars ~3× bigger, drawn procedurally (body tinted, details untinted, number plate), card faces drawn in code with clear type icons, smooth easing everywhere, particle effects (exhaust, sparks, skid marks, confetti), title screen with animated background.

### 5.6 Audio
`Sfx.play(&"name", opts)` — named cues, voice pool, pitch variation, buses `Sfx`/`Ui`. Cues are synthesized (Python/numpy → WAV in `game/assets/sfx/`, generator script committed in `tools/sfx/`), plus v1 mp3s where better. Music: port v1 dynamic stem system (`Music.set_context(&"menu"|&"lobby"|&"race_calm"|&"race_tense"|&"final_lap"|&"podium")`).

## 6. Text (`game/ui/text/`)
`Txt` static helpers: `Txt.reason(key, args) -> String`, `Txt.event(ev, names) -> String` (journal/caption sentences), `Txt.step_name(step)`, `Txt.card_title(def)`, `Txt.card_rules(def)` (effect text generated from symbols), glossary/rules help pages. All French text in this folder.

## 7. Screens & navigation
`Router.go(&"main_menu"|&"setup"|&"lobby"|&"garage"|&"race"|&"results"|&"settings"|&"how_to_play", params)` with fade transitions. Main menu: Course locale, En ligne, Comment jouer, Options, Quitter (+ Reprendre si sauvegarde). Setup: track picker with live preview, laps, 1–6 seats (name, colour, Humain/Bot + niveau, handicap), Garage options, seed (advanced). Results: podium, per-player stats (Chaleur dépensée, tête-à-queue, aspirations, boosts, vitesse max), Rejouer / Nouvelle course / Menu.

## 8. Online
Port v1 transport (ENet listen-server, noray NAT punch/relay with the same share-code format `host:oid`, direct IP + UPnP). Host authoritative: clients send commands; host validates with `RaceEngine.submit`, broadcasts per-viewer redacted event batches + periodic/sync snapshots. Protocol version handshake, stable seats, host-only return to lobby, clean error screens, graceful disconnect (bot takes over a dropped seat, option). See `docs/audit/architecture.md` §3.

## 9. Debug/QA hooks
`godot -- --demo-race[=seed] [--bots=4] [--shots=DIR] [--fast]` runs an all-bot race through the real UI and (with `--shots`) saves numbered screenshots at key beats, then quits. Used by agents to look at the game. `--scene=<route>` opens a screen directly with mock data.


## 10. Wave-1 amendments (authoritative over earlier sections)
- Engine events beyond §3.6: `draft_discard`, `garage_ready`, `direct_play`, `refresh`, `refresh_toggled`; Heat costs use `cost_paid`. Extra fields: `cards` on cooldown/spin_out, `distance` on slipstream, `cause` on discard. The exhaustive list is game/core/README.md.
- Viewer snapshots carry no `config.seed`; `snapshot(viewer).me.discard` is the viewer's own discard pile.
- Slipstream boost is OPTIONAL, per symbol (advanced rules: "may be increased by #"; a player may have 2+ boost cards in play). UI offers « Aspiration +2 », one button per `options.actions.slipstream.boost_choices` value (« Aspiration +3 (bonus +1) »…), and « Non merci »; command `{use, boost:int}`; ghost preview `preview_move(p, 0, true, boost)`. Supersedes §2's "slipstream boost auto".
- Settings volumes: master, music, sfx, ui, ambience; `Settings.scaled_duration()` / `is_instant()`; `Look.motion()` for UI tweens.
- Music contexts: menu, lobby, garage, race_calm, race_tense, final_lap, podium; stingers `final_lap`, `victory`. Music starts at the first `Music.set_context` call (screens/director must call it).
- Seat colours: `Look.player_color(i)` is the only source; `CarColors.color(i)` delegates to it.
- Router wraps scene changes in `SceneTransition.cover/reveal` and calls `KitToast.clear_all`.
- Accelerate and optional symbols: see §2.11 (`set_accelerate` and the `accelerate_set` event no longer exist; Accelerate is `use_symbol`). UI checklist shows each optional symbol as an explicit choice.

## 11. Wave-2 amendments

- Launch flags (boot): `--demo-race[=seed] --bots=N --track=id --laps=N --garage=off|draft|quick --demo-humans=N --shots=DIR --fast --scene=<route> --resume`. Parsed by `session/launch_args.gd`, exposed as `Session.launch_options`. The Session pacing contract lives in `game/session/README.md`.
- Save ownership: a match deletes `user://saves/current.json` only if it wrote or resumed it; `Session.start_local(..., persist=false)` for throwaway matches (mock screens, attract race).
- `Session.preview_move(p, extra, as_slipstream, slip_boost)` mirrors the engine; each slipstream choice previews its own ghost.
- Accelerate is a one-shot `use_symbol` row ("Utiliser (+N)"); Refresh is an explicit toggle, off by default.
- Card back is neutral (flag mark, no "CHALEUR"), so face-down cards never read as Heat.
- French elision: `TxtEvents.de(name)` ("d'Inès", "de Léa") is the single helper; `who()` callers use `de_who()`.
- Skip button reads « Passer »; animation speeds are Normale / Rapide / Instantanée everywhere.
- Seat handicaps are remembered in `Settings.last_seats`.
- Screenshot drivers: race `--demo-race … --shots=DIR`; screens `res://ui/screens/common/screens_shots.tscn --shots=DIR [--only=…]`.

## 12. Wave-3 amendments (online)

- `game/net/README.md` is the reference for the transport, wire format (`PROTOCOL_VERSION`, zstd framing, size caps), security checks, flood guard and drop policy; `game/session/README.md` "Online" documents `start_host` / `start_client`, `RemoteHostBackend`, `ClientBackend` and the client **viewer engine** (check / preview_move from the viewer's own redacted snapshot; options of the own seat are the host's exact values).
- Seats are stable; reconnect tokens survive a crash (`user://net_rejoin.json`, heartbeat). A dropped remote seat goes to a bot after 30 s unless the host chooses « Attendre »; the host can still hand it over later (« Confier à un ordinateur »).
- Online screen variants are registered routes (`online_garage`, `online_results`) via `OnlineRoutes`; `Router.register_route` is public API for that.
- Online matches are never saved. The client input is locked between a submit (`reason "sent"`) and the host's answer.
- Screenshot driver: `res://ui/screens/online/online_shots.tscn` (in-process puppets).

## 13. Wave-5 amendments (polish)

- Theme helpers: `Look` (autoload) holds the constants; its script is also the static class `Palette` (`Palette.player_color(i)`, `Palette.hex(c)`, `Palette.symbol_color(kind)`…). Call statics as `Palette.x(...)`, never on the autoload instance. `CarColors.color(i)` delegates to it.
- Hall of Fame cars fade off the board when their rank is announced (`BoardView.set_car_visible`) and stay hidden on resume; they occupy no spot (§2.5).
- Board camera: `BoardView.frame_span(p, to_progress)` frames a car and the road ahead. The plan opens on the car and its likely reach (top 4 Speeds of the hand), the corner beat frames the car and the corner it crossed, and the board's free area excludes the forecast box. `board_view.gd` (camera, input) extends `board_stage.gd` (layers, cars, animations); overlays in `board_overlays.gd`.
- Hot-seat: a bot turn covers the hand (non-clickable « Main cachée pendant le tour des autres. », dimmed shifter/counters); a human turn needing a cover shows « À toi, Léa ! » with an « Afficher ma main » primary button. Keyboard: Space toggles the focused hand card (Enter no longer does), Tab walks shifter → hand → primary.
- Plan forecast: stress and « + » surprise cards are counted separately (`Txt.Race.plan_speed(low, high, stress, plus)`).
- Action panel: rows ordered by priority (required, available, done, unavailable); « Autres actions plus bas ↓ » when rows are below the fold; mandatory tag on its own line.
- Journal / narration: third person for other drivers; redundant lines (« + » symbols, slipstream move, corner Heat) are folded into the action they belong to; a resumed race restores the tracker, strip and narration of the current turn.
- Quick-start Garage: each local human sees « Tes améliorations » (title + rules of the dealt upgrades) at their first plan. The Garage help page shows an icon legend of the symbols (mandatory ones flagged).
- Sounds: every flip / symbol / Refresh toggle / payment has its own cue; podium cue on ranks; `KitButton.press_cue` (`ui_back` for back / cancel). `Music.shutdown()` / `Sfx.shutdown()` release streams on exit.
- Session layering: `session_view.gd` = state + queries; `session_match.gd` = match signals, commands, bot pump, autosave; `session_local.gd` = lifecycle (start / restart / end / resume); `session.gd` = online + `seats_changed` (see §14). Backends emit through `MatchBackend._publish` / `_refuse`.
- Settings: F11 or Alt+Entrée toggles fullscreen. Setup: the seed is behind « Options avancées ».
- Text: `Txt.UI` = `txt_ui.gd` (screens) extending `txt_ui_common.gd` (generic); `Txt.Race` = `txt_race.gd` → `txt_race_beats.gd` (beat captions) → `txt_race_actions.gd`.
- Song modules (`tools/music/songs/*.py`, offline Python composition data: patterns, melodies, arrangement) are exempt from the 250-line rule: grille_de_depart 345, ligne_droite 367, paddock_74 365, reel_du_pilote 410, trailer 480.
- Files still over 250 lines (accepted, split when next touched): txt_events 372, card_face 356, theme_controls 313, net_link 296, hand_view 291, session_local 287, race.gd 288, track_segmenter 280, lobby_room 270, net_host 267, gear_shifter 265, board_stage 263, setup 261, lobby 260, track_model 260, txt_race_actions 251.

## 14. Track editor amendments (authoritative over earlier sections)

The v1 track editor is back, rebuilt on the v2 patterns (kit components,
`Look`, `screen_base`, `Router`, `Txt`, `KitToast` / `KitModal`, keyboard and
status-bar hints). References: `game/track/README.md` (library, writes,
validation, guard), `game/ui/kit/README.md` (TrackPicker, TrackThumb,
TrackPickerDialog), `game/session/README.md` and `game/net/README.md` (track
documents in saves and online). Screenshots: `docs/shots/tracks/`,
`docs/shots/editor/` (drivers `ui/screens/common/tracks_shots.tscn`,
`ui/screens/track_editor/editor_shots.tscn`).

**Routes.**
- `&"tracks"` « Circuits » (main menu entry): every built-in and player track
  in a TrackPicker (drafts included, « Incomplet » chip), large preview,
  stats and validation report; Nouveau circuit (N), Modifier (Entrée /
  double click), Dupliquer (D), Renommer (R), Supprimer (S, confirmed),
  Essayer (E: 1 human + 3 computers, never saved). Params `{"track_id"}`
  select that track.
- `&"track_editor"`: params `{"track_id": id}` (open), `{"new": true}`
  (default oval), `{"copy_of": id, "name": copy name}` (an **unsaved** copy:
  nothing is written until Enregistrer / Essayer). Modes Tracé / Cases /
  Secteurs / Décor / Couleurs / Réglages (F1–F6) on the race board itself,
  undo / redo (one step per gesture, recorded only if the gesture changed
  something; refused mid-drag), live validation pinned under the inspector,
  Enregistrer (Ctrl+S, works even while a text field has focus), Copie,
  Essayer (saves first). Leaving with unsaved changes (Retour, Échap, the
  window's close button) asks « Enregistrer avant de quitter ? » with
  « Enregistrer et quitter » as the Entrée default, « Quitter sans
  enregistrer » and « Continuer l'édition »; leaving goes back with
  `Router.back({"track_id": id})` so « Circuits » (or the setup screen)
  selects the track just edited.
- `Router.back(params_patch := {})` merges a patch into the previous route's
  params.

**Built-in vs player tracks.** Built-ins live in `res://assets/tracks` (id =
basename), player tracks in `user://tracks` (id `user:` + basename). Every
picker (manager, setup dialog, lobby dialog, lobby field) groups them under
« Circuits officiels » / « Mes circuits » with an « Officiel » / « Perso »
chip. Players never rename, delete or overwrite a built-in: the editor opens
it read-only (drags warn « Lecture seule »), « Dupliquer pour modifier »
turns it into an unsaved player copy. Only a game run from the sources
(`TrackLibrary.can_write_builtin()`, feature "editor") saves built-ins in
place.

**TrackLibrary write API** (`track/track_store.gd`): `save_user(doc, name,
existing_id := "")`, `save_builtin(doc, basename)` (sources only),
`duplicate_track(id, new_name)`, `rename(id, new_name)`, `delete_user(id)`,
`name_error(name, except_id)`, `unique_name(base, suffix)`, `slugify(name)`;
failures return `""` / `false` with `TrackLibrary.last_error`
(`Txt.Tracks.error`). Writes are atomic (temporary file checked, then
renamed). Listing is sorted with accents folded and keeps track summaries in
a persistent index keyed by file content (`track/track_index.gd`);
`TrackInfo.revision` changes on every save (thumbnail cache key).

**Playable implies network-safe.** `TrackValidator` applies
`TrackDocGuard`'s limits as errors (points, scenery, bleachers and crowd
budget, map bounds, loop length), so a saved playable track is always
accepted by clients; the guard also refuses scenery over the drawing budget
(`doc_too_heavy`). The editor clamps drags into the map and refuses points /
items past the caps. Race pickers (setup and lobby) list playable tracks
only, any number of them, through `TrackPickerDialog` (search from 7
tracks, type-to-search); the setup screen explains a requested draft /
missing track; `Net.set_race` refuses drafts (`track_unplayable`).

**Online track transfer.** Built-ins are referenced by id; a player track's
document travels in the lobby view (preview) and in START / SYNC, checked by
`TrackDocGuard` on the client (≤ 1 MiB; protocol version 2). When the host
runs from the sources its built-ins travel as documents too (they may differ
from the shipped files), and clients use that document. Saves embed the
document of player tracks (and of built-ins in developer builds); resume
uses the embedded document as a trusted local save and never falls back to
a file that may hold another geometry.

**Files.** Over 250 lines after this feature: none of the new files;
accepted older ones as listed in §13 (`session_local.gd` is now 126 lines,
`net_host.gd` 249, `lobby.gd` 251, `setup.gd` 252).

## 15. Board look (tabletop) — authoritative over §5.5 for the board

**Look.** The board is a printed premium board-game board: flat vector
tones, thin ink keylines, soft baked drop shadows, no pixel grain. It is
the only board look (race, setup / lobby previews, title-screen attract
race, track editor) and sits with the flat UI (charcoal panels, cream cards,
mustard accent). Code and layer details: `game/presentation/board/README.md`
("Look").

**Layers** (bottom → top, `presentation/board/`, assembled by
`board_layers.gd`): ground (flat field, broad smooth drift, lighter apron
toward the road, baked shadows, faint paper tooth) → road (ink keyline,
pale race-line lip, dark outer lip, flat asphalt with a slow drift) →
markings (kerbs on a continuous band with a keyline, lane dashes,
separators, grid brackets, chequered line, corner lines) → scenery (rocks;
bleachers: slab, tiers, roof over the back ~40 % with seams and a
kerb-coloured fascia, a calm muted crowd that fades to a tint strip when
small; tree canopies in four global passes so a clump reads as one mass
with its highlight on the outer lit edge) → skids, ghosts, cars, particles
→ faint cloud shade → corner signs, popups. Smooth variation is
band-limited noise (1–3 octaves faded out by `fwidth` before pixel size).
Strokes and filled shapes are anti-aliased with a feather kept near one
screen pixel at any zoom (`ink.gd`: stroked layers redraw when the zoom
crosses an octave).

**Colours (data-driven).** Everything comes from the track document:
`TrackStyle` (asphalt and its two drift tones — "Nuance claire / foncée" in
the editor —, race-line lip, kerbs a/b, lane, start, corner and space
lines, vegetation a/b) and the `ground_theme` (`TrackGround` presets grass,
dirt, sand, snow, rock: base, accent, vein, drift contrast, apron, shadow
strength, tooth). Presets are code, not document data: the format is
unchanged and no field was added. The asphalt drift averages to the picked
asphalt colour. Light themes stay at least 0.08 below the cream cards in
luminance; every theme separates from the asphalt; rocks are pushed darker
when too close to the ground; a race-line lip that barely contrasts with
the ground gets a darker, wider keyline; the bleacher fascia uses kerb b as
stripes only when it stands out from the roof.

**Soft masks.** `board_masks.gd` + `mask_baker.gd`: road drop shadow (R),
apron halo (G) and scenery shadows (B, stand roofs cast a longer one) are
rendered once per track in a throw-away SubViewport (2.5 world units per
texel, ≤ 1024 px a side), blurred on a worker thread (blur radii in world
units), and shared by ground, asphalt and paint (a tree over the road casts
one unbroken shadow). The ground never pops: the masks fade in (0.4 s);
`set_track` with the same track id keeps the current ones until the new
ones swap in, and a request for identical geometry and scenery bakes
nothing. The fade has two groups (road, scenery). A board detached
mid-bake bakes again when it returns. Headless (tests) skips the bake.

**Editor.** Colour and theme edits only touch uniforms and small redraws
(no re-bake). Geometry and scenery edits rebuild their layers; masks
re-bake after 0.35 s of quiet (longer than the 0.12 s drag rebuild), so a
drag bakes once when it pauses or ends. During a drag the stale group
dims out (road shadow and apron for a trace drag, scenery shadows for a
décor drag) and fades back after the bake, so nothing trails behind the
moved item. The placement ghost and the palette swatches use the board's
own painters (ghost translucent as one picture).

**Screenshots.** `docs/shots/look/` (drivers `board_demo_look.tscn`,
`board_demo_race.tscn`), `board/`, `editor/`, `tracks/`, `race/`,
`screens/`, `online/`; the prototypes stay in `docs/shots/proto/`.


## 16. Music amendments (authoritative over §5.6 and §10 for music)

- **Songs.** Four original songs synthesized by `tools/music/` (« Ligne droite »
  main theme, « Paddock 74 », « Reel du pilote », « Grille de départ ») plus the
  older third-party « Coop ». Ids, main theme, new-track default and the stable
  per-track default live in `MusicCatalog` (`game/audio/music_catalog.gd`, pure
  constants); French titles and themes in `Txt.Music`. Reference:
  `game/audio/README.md` "Songs".
- **Song per track.** A track document may carry `"music"` (song id); missing or
  unknown → a stable hash of the track id over the race pool. Built-ins:
  Limoilou → Reel du pilote, Orsainville → Grille de départ. Menus, setup,
  lobby, « Circuits » play the main theme; race, Garage and results play the
  match's track song (online clients get it with the host's document); the
  editor plays the edited track's song softly (`lobby` mix) and its « Musique »
  choice (Réglages) is an undoable edit. `track/` (validator, guard, parser) may
  read `MusicCatalog`, the only audio type outside `audio/` besides the autoload.
- **Contexts.** New `final_lap_calm` (final lap while deciding). The race context
  follows the on-screen state (`presentation/race/music_mood.gd`): calm while
  players decide, tense while a turn resolves on screen (held four bars between
  the beats of one resolution, so a quick React or discard choice does not flap
  the mix; one bar once planning comes back), final lap variants, podium;
  skipped beats, and instant beats with no local human, never count. A song
  switch waits for the next bar line.
- **Loudness.** Every context plays at the same loudness on every song
  (`tools/music/song_tres.py` scales each context's levels to its target:
  race_calm -21, race_tense -14.8, final_lap -14 LUFS…; `game/audio/README.md`
  "Loudness"). Stingers duck the music by 6 dB; the `Music` bus ends in a -1 dB
  hard limiter. Songs load on demand (`DynamicMusicLibrary` holds paths).

## 17. Unified driver setup (authoritative over earlier setup / lobby layout notes)

- **One layout.** The local setup (« Course locale ») and the online lobby use
  the same two columns (`ui/screens/common/setup_layout.gd`, left column 400 px):
  left, the CIRCUIT panel (`circuit_panel.gd`: name, stats, track badge in the
  title row, « Changer », flat preview, « Tours ») then the MODULE GARAGE panel
  (`course_panel.gd`: mode, description, card sets in a draft); right, the
  PILOTES panel (`driver_table.gd`) closed by one footer (`setup_footer.gd`:
  status left, secondary ghost action, primary button right). Online adds a
  compact panel on top of the right column (`online/lobby_invite.gd`): invite
  (share code / addresses, « Copier ») for the host, connection state for a
  client. Six seats fit 1280×720 without scrolling; 1920×1080 scales.
- **One driver table.** Columns: colour swatch, name, « Pilote » (type),
  « Niveau », « Handicap », online « État », remove / kick. Header: « PILOTES ·
  n/6 » and one « AJOUTER » group (local: Humain, Ordinateur; host: Humain,
  Ordinateur, Place en ligne; client: none). Rows are plain dictionaries
  (`name, color_index, kind: human|bot|remote|open, bot_level, handicap, me,
  tag, state, edit_*, action: ""|remove|kick, action_block`) built by
  `SetupModel.rows()` (local) and `online/lobby_seats.gd rows()` (online); a
  cell is an input only when its `edit_*` flag is set, otherwise plain text.
- **Flat, no card-in-card.** Only one level of surface: the column panels.
  Rows have no border, radius or shadow, just a 1 px divider below; the
  « toi » row has a 3 px mustard bar on the left and a light mustard tint (and
  a « TOI » tag; a client tags the host's seat 0 « HÔTE »; the tag ends the
  « Pilote » cell so the name keeps its width). Only the name column
  stretches: every other cell has a fixed width equal to its column head, so
  heads and cells line up at any window size. « Niveau » is empty for anyone
  but a computer. The track preview is a flat well, the footer
  a plain row under a divider. Inputs in rows use compact paddings.
- **Online rights.** The host edits every seat but a remote player's name and
  colour (level, handicap, kind of its own seats, card sets, colours; kick).
  A client edits only its own name and colour: `identity` message (C→H, `name`,
  `color`), validated by the host (name cleaned like a hello; colour must be
  free; no other driver with that name; lobby only) then rebroadcast; refused
  → the host resends the view to that peer with the reason (toast). The
  client keeps its identity (`Settings.online_identity`, `Net`, entry field)
  only once a lobby view shows it. Two drivers with the same name block the
  start online as locally (« Deux pilotes s'appellent… »). Colour clashes
  in a host seat list move the later seat to a free colour, as locally.
  `PROTOCOL_VERSION` 3. The seed stays local-only (« Options avancées »).
