# `session/` — the current match (autoload `Session`)

Screens talk **only** to `Session` (never to `RaceEngine`). It owns the match
for local and online play (DESIGN §5.1). Layering:
`session → core, track` only (no `ui/`: French text, colours and scenes stay in
`ui/`).

| File | Role |
|---|---|
| `session.gd` | the autoload: online matches (extends `session_local.gd`) |
| `session_local.gd` | lifecycle: start / restart / end, save summary, resume (extends `session_match.gd`) |
| `session_match.gd` | match signals, commands, bot pump, event publishing, autosave (extends `session_view.gd`) |
| `session_view.gd` | state, every read query |
| `match_setup.gd` | seat/config validation for `start_local` |
| `seat_info.gd` ★`SeatInfo` | a seat: `name`, `color_index`, `kind` (`HUMAN`/`BOT`/`REMOTE`), `bot_level` |
| `match_backend.gd` ★`MatchBackend` | interface of "where the engine runs" |
| `remote_host_backend.gd`, `client_backend.gd`, `viewer_engine.gd`, `match_wire.gd`, `command_guard.gd` | online (see "Online") |
| `local_backend.gd` | engine on this device + device redaction |
| `bot_pump.gd` | one bot "beat" (pure helper) |
| `match_stats.gd` | per-player stats from public events (results screen) |
| `match_track.gd` | which TrackModel a match runs on (`for_start`: `track` / `track_unplayable`); documents for saves / clients (`document_of`, `for_resume`, `for_client`) |
| `save_store.gd`, `save_codec.gd` | `user://saves/current.json`, save contents, card registry |
| `launch_args.gd` | command-line parser used by `ui/screens/boot.gd` |
| `scenarios/` | QA scenarios: open the game at a precise race moment (`--scenario`, see `scenarios/README.md`) |
| `settings.gd` | the `Settings` autoload (see `audio/README.md`) |

## Starting a match

```gdscript
var seats: Array[SeatInfo] = [
	SeatInfo.human("Léa", 0),
	SeatInfo.bot("Max", 1, SeatInfo.AGGRESSIVE),    # PRUDENT 0 / BALANCED 1 / AGGRESSIVE 2 (= BotDriver)
]
var config := RaceConfig.make([], 0, seed)          # laps 0 = track default
config.garage = {"enabled": true, "regular": true, "advanced": false, "quick_start": false}
if not Session.start_local(config, "limoilou", seats):
	KitToast.show_on(self, Txt.reason(Session.last_error), &"danger")
else:
	Router.go(Session.entry_route())                # &"garage" when drafting, else &"race"
```

- Seat index = engine player id. `config.players` is rebuilt from the seats
  (names from seats; `handicap` kept from `config.players[i]` when the sizes
  match, else 0). The caller's config is not modified; `Session.config()` is
  the one in use.
- `last_error` keys (all have `Txt.reason(key)`): `track` (unknown / invalid
  track), `track_unplayable` (TrackValidator errors: a player draft),
  `player_count` (0 or > 6 seats, or config.players of another size),
  `remote_seat`, `garage_pool`; resume: `no_save`, `save_invalid`,
  `track`, `track_missing`. Track keys also have `Txt.Tracks.error(key)`.
- Any id of `TrackLibrary.list(true)` can be raced: built-in (`limoilou`) or
  player track (`user:ma_piste`).
- `restart(seed := -1)` replays the same setup (new random seed by default):
  "Rejouer" on the results screen. It reuses the match's TrackModel (a
  resumed player track whose file is gone still restarts).
- `end_match()` forgets the in-memory match: an unfinished local race **stays
  saved** (menu "Reprendre"), a finished one's save is deleted (only if
  this match owns it, see Save / resume).
  `abandon()` deletes the save (if owned, or when no match is open), then
  `end_match()`.
- `start_local(config, track_id, seats, persist := true)`: `persist = false`
  opens a throwaway match (mock screens) that never writes nor deletes the
  save, even with a local human seat. `restart()` keeps the flag.

## Reading the match

| Call | Returns |
|---|---|
| `phase()` | RacePhase string (`""` without match) |
| `entry_route()` | `&"garage"` (DRAFT / GARAGE_REVIEW), `&"race"` (PLAN / RESOLVE), `&"results"` (FINISHED), `&"main_menu"` (no match) |
| `has_match()`, `is_active()` (loaded, not finished), `is_finished()` | bool |
| `seats`, `seat(p)`, `names()`, `track_id`, `track_model()`, `config()` | setup |
| `track_name()`, `track_is_builtin()` | the match's track name / kind: use these on screens, an online client may not have a player track's file (`Ui.track_name(id)` would show the id) |
| `local_humans()` | human seats of this device = the device's viewers |
| `waiting_for()`, `waiting_for_local_humans()` | who the race waits on |
| `options(p)`, `preview_move(p, extra, as_slipstream := false, slip_boost := -1)`, `check(p, cmd)` | engine views (core README) |
| `view_snapshot(viewer)` | snapshot for a local human (has `me`) or `RaceEngine.OMNISCIENT` (spectator/demo device) |
| `public_snapshot()` | snapshot without any hand (viewer `Session.PUBLIC_VIEWER`) |
| `stats()`, `stats_of(p)` | `MatchStats.KEYS` → int per player; labels `Txt.UI.stat_label(key)` |
| `ranking()` | player ids, winner first (empty until the end) |
| `journal()` | every event published for this match (after a resume: the saved tail, 400 events) |
| `card_face(id)` | public card dict for an id seen in events; pass `Session.card_face` to `Txt.event(ev, names, colors, Session.card_face)` so `symbol_used` / `cost_paid` / `speed_chosen` name their card |

Stats keys: `heat_paid` (= `heat_corner + heat_shift + heat_boost + heat_upgrade`),
`cooldowns`, `spin_outs`, `stress_taken`, `slipstreams`, `boosts`,
`adrenaline`, `max_speed`, `corners_passed`, `corners_clean` (no Heat paid),
`blocked`, `spaces`, `symbols_used`.

## Signals

| Signal | When |
|---|---|
| `match_started` | after `start_local` / `resume` (before the setup events) |
| `events_published(events: Array[Dictionary])` | every accepted command (and the setup events at start), **already redacted for this device**, in engine order. One emission per engine command. |
| `snapshot_changed(snapshot)` | after each `submit` / `pump` / start, with `public_snapshot()` (built only if connected) |
| `phase_changed(phase)` | RacePhase changed (garage screen: leave on `"PLAN"`) |
| `match_ended(ranking: Array[int])` | `race_finished` seen (own save already deleted) |
| `command_refused(player, result)` | asynchronous refusal (online client only; local refusals are the `submit` return value) |
| `seats_changed` | online: a seat changed kind (bot takeover, player back) |

**Device redaction.** Private events (`private_to: p`, today the `draw`
cards) keep their `cards` only when `p` is a local human. With no local human
(all-bot demo, spectator) the device sees everything. With several local
humans (hot-seat) the events carry *each* of their draws: the race screen must
only display the cards of the human currently holding the device.

Late attach: a screen that opens after `start_local` (the usual case) builds
itself from `public_snapshot()` / `view_snapshot(p)`; the setup events are in
`journal()` if it wants to animate the start (`race_started`, first `draw`s,
`round_started`).

## Commands

`submit(player, cmd) -> CmdResult`. On success the events are published
(signal) **before** `submit` returns; `result.events` is the same device copy.
On refusal: `result.reason` / `reason_args` → `Txt.reason(...)`. Any seat may
be submitted for locally (the UI should only submit for `waiting_for_local_humans()`).

## Pacing contract (bots) — read this, race-screen authors

Session never runs bots on its own while a UI is attached (`auto_pump` is
false by default). The presentation pumps:

```
func _on_queue_drained() -> void:            # director: all beats played
	if Session.bots_pending():
		await get_tree().create_timer(think_delay).timeout   # optional, scaled by Settings
		Session.pump()                       # → events_published → director queue
	elif Session.waiting_for_local_humans().is_empty() and not Session.is_finished():
		pass                                 # waiting on a remote player (online)
	else:
		show input for the waiting local human(s)
```

- `bots_pending() -> bool`: the race waits on at least one bot of this device.
- `pump() -> bool` (alias `step_bot()`): **one beat**. In `PLAN` and
  `GARAGE_REVIEW` (simultaneous decisions) *every* waiting bot submits at once,
  so bots plan immediately when the presentation pumps (the standings can show
  "a planifié ✓" while humans think); in `DRAFT` and `RESOLVE` the single
  waiting bot submits **one** command (a React step can take several beats:
  cooldown, boost, end_react…). Returns false if no bot had anything to do.
  Each command still produces its own `events_published` emission.
- Typical round: humans plan (submit) → director drains → `pump()` (bots plan;
  the last plan reveals the round) → director plays `plans_revealed`, turn 1…
  → after each drain, `pump()` again while `bots_pending()`; stop when a local
  human is waiting.
- Pumping when bots planned before the humans is fine: the last plan (human
  or bot) triggers the reveal.
- Headless (tests, tools, `--fast` without UI): `run_bots(max_beats)` pumps
  until no bot is waiting; or set `Session.auto_pump = true` and every
  `start_local` / `resume` / `submit` runs the bots synchronously until a human
  is needed (an all-bot race finishes inside `start_local`).

## Save / resume

Autosave after every `submit` / `pump` / start, **only when the match has at
least one local human** (all-bot demos never touch the save) and
`Session.autosave` is true (and the match was not started with
`persist = false`). A match **owns** the save once it has written it
(autosave) or loaded it (`resume()`); only an owning match deletes it, when
the race finishes, on `end_match()` of a finished race, or by `abandon()`.
So an all-bot demo or mock screen never wipes the player's saved race.

- `has_save()`, `save_summary()` → `{track_id, track_name, track_builtin, names, round (0 = garage), phase, saved_at}`;
  menu label: `Txt.UI.resume_detail(summary.track_name, round, names)`.
- `resume() -> bool` restores the match and its stats, then
  `Router.go(Session.entry_route())`. A corrupt save is deleted (`save_invalid`).
- `open_save_data(data, persist := false) -> bool`: the same restore from
  save contents in memory (no disk). `persist = false` (QA scenarios) never
  writes nor deletes the save; a finished race gets its `ranking()` back.
- **Player tracks in saves**: the save embeds the track document
  (`track_doc`), so the race resumes on the geometry it was played on even
  if the file was edited or deleted since. The embedded document is a
  trusted local save (`TrackLibrary.from_document`, no network guard); if
  it cannot be parsed, resume fails with `track` and **never** falls back to
  a file that may hold another geometry. A save without `track_doc` (older
  saves) loads the file; if the file is gone: `last_error = "track_missing"`,
  the save is **kept** (the file may come back; the menu can offer
  `abandon()`), and `save_summary().track_name` falls back to the id.
  Built-in tracks are referenced by id only, except when the game runs from
  the sources (`TrackLibrary.can_write_builtin()`): a built-in may have been
  edited in place, so its document is embedded / sent too
  (`MatchTrack.document_of`).

Save format (`user://saves/current.json`, JSON): `{"format": "chaleur-save",
"version": 1, "track_id", "track_doc" (player tracks only), "seats": [SeatInfo dicts], "snapshot": omniscient
engine snapshot, "stats": MatchStats dict, "journal": [last 400 events],
"saved_at": unix seconds}`. A resumed race replays identically (tested).

## Online

The `Net` autoload (`net/README.md`) runs the lobby and builds online
matches through the calls below; screens keep using the API above. Online
matches are **never saved** (no autosave, `restart()` returns false: the
host uses `Net.rematch()`).

| File | Role |
|---|---|
| `session.gd` | `start_host`, `start_client`, seat takeover / restore (lifecycle of local matches: `session_local.gd`) |
| `remote_host_backend.gd` | host: a LocalBackend that also serves remote seats |
| `client_backend.gd` | client: no engine; host-synced state + viewer engine |
| `viewer_engine.gd` | RaceEngine rebuilt from a viewer-redacted snapshot (check / preview only) |
| `match_wire.gd` | in-match messages (shapes in `net/README.md`) and their checks |
| `command_guard.gd` | exact shape check of a command received from the network |

```gdscript
# Host (Net does this on start_match): REMOTE seats bound to transport peers.
Session.start_host(config, "limoilou", seats, {1: peer_id}, func(b): b.outgoing.connect(send))
# Client (Net does this on the host's START message):
Session.start_client(start_msg, func(b): b.outgoing.connect(send_to_host))
```

- `is_online()`, `is_host()`, `is_client()`; `match_backend()` (net/ only).
- **Player tracks online**: the host's START / SYNC carry `track_doc` (the
  TrackModel's normalized document) when `track_id` is `user:…`; the client
  builds its model with `TrackLibrary.from_remote` (TrackDocGuard: never
  trusted) and **never reads its own `user://tracks`** for a host's track,
  even if it has a file with the same id. A missing or refused document, or
  an invalid id → `start_client` fails with `track`. Built-in ids are loaded
  locally.
- **Host** (`RemoteHostBackend`): the engine runs here, authoritative; bots
  run only here (REMOTE seats are not bots: `pump()` ignores them).
  `local_humans()` = the host's HUMAN seats; the host device never sees a
  remote player's draws (`spectator_sees_all` is off online). Every
  accepted command — local, bot or remote — is sent to each connected
  remote seat as its own `RaceEngine.redact(events, seat)` batch plus a
  sync (`snapshot(seat)`, `options(seat)`, `pending_players()`), *before*
  the local `events_published`. Remote commands arrive through
  `receive(peer, msg)`: accepted only for the seat bound to that peer and
  after `command_guard.gd`; their events reach the host's screens through
  `events_published` like any other (then snapshot_changed / auto_pump run
  as after a local submit). Refusals go back to the sender only.
- **Client** (`ClientBackend`): `submit(own seat, cmd)` sends and returns
  ok with `reason == &"sent"` (nothing changes yet); the verdict arrives as
  `events_published` (the events of everyone's commands, redacted for this
  seat) or `command_refused(player, result)`. `submit` for another seat:
  `not_your_seat`; after the link closed: `not_connected`. `local_humans()`
  = `[own seat]`; on the client, `seats[own]` is HUMAN, bots BOT, every other
  seat REMOTE. `bots_pending()` is always false. `stats()` and `journal()`
  are rebuilt from the received events (a rejoining client gets the host's
  stats, and an empty journal: build from the snapshot).
- **Synchronous answers on the client** (no round trip): `options(own)`,
  `view_snapshot`, `public_snapshot`, `waiting_for`, `phase` are the
  host's values from the last batch (exact). `check` and `preview_move`
  use a viewer engine rebuilt from the redacted snapshot after every
  batch: exact for every `preview_move` (all cars, slipstream ghosts,
  reveal-choice forecasts) and for checks of plan / discard / cooldown /
  slipstream / symbols / direct play / draft picks; boost, adrenaline,
  end_react, unplan and garage_ready answer from the host's options. Hidden
  piles are placeholders, so a check that would read a hidden pile's
  content could differ: the host's verdict wins (`command_refused`).
  `options(other seat)` is the viewer engine's guess (avoid it).
- **Seats during a match** (host): `take_over_seat(p, level)` turns a
  dropped REMOTE seat into a BOT (`seats_changed` on every device);
  `restore_remote_seat(p, peer)` gives it back (full SYNC to that peer);
  `unbind_remote_seat(p)` stops sending to a gone peer. Race screen:
  **listen to `seats_changed` and pump if `bots_pending()`** when idle
  (a takeover may happen while waiting on that seat).
- Signals: `seats_changed` (both sides), `command_refused` (client),
  `phase_changed` / `snapshot_changed` after a SYNC too (rejoin, resync).
- UI on a client: after a `submit` that returned `&"sent"`, lock the input
  until `events_published` or `command_refused` arrives (toast
  `Txt.reason(result.reason, result.reason_args)` on refusal). Quitting an
  online race is `Net.leave()` (not `Session.end_match()`); the host's
  results screen calls `Net.rematch()` / `Net.return_to_lobby()`.

## Command line (`ui/screens/boot.gd`, parsed by `launch_args.gd`)

```
tools/godot.sh -- [flags]
  --demo-race[=SEED]     all-bot race through the real UI (seed random if omitted)
  --bots=N               demo cars, 1..6 (default 4), names Txt.UI.default_name(i)
  --track=ID             track id (default limoilou)
  --laps=N               laps (default: the track's)
  --garage=off|draft|quick   Garage module for the demo (draft = Regular cards)
  --shots=DIR            screens save numbered screenshots there, then quit
  --fast                 skip / shorten animations
  --scene=ROUTE          open a screen directly (params {mock = true}), e.g. --scene=results
  --resume               resume the saved race
  --scenario=NAME[,NAME…]  open a QA scenario (scenarios/README.md); with --shots=DIR
                         save DIR/NAME.png once settled and quit (exit 1 on failure)
  --scenario-list        print the scenario names and quit
  --hold                 scenario: stay open after the shots
  --hints                scenario: keep the first-time hints (hidden by default)
```

Demo: `Session.start_local` (all bots, levels Équilibré / Agressif / Prudent in
turn), then `Router.go(Session.entry_route(), {demo = true, shots_dir, fast})`
(`&"garage"` when drafting). The same flags are in `Session.launch_options`
so a screen opened later (garage → race → results) still knows them. If no
screen can be opened in a non-menu mode, boot quits with code 1.

## Tests

`tools/test.sh session` — lifecycle, entry routes, bot pump / full 4-bot race,
auto_pump, hot-seat redaction, save/resume JSON round trip (identical
continuation), player tracks (`test_session_user_track.gd`: embedded document,
edited / deleted file, `track_missing`, `track_unplayable`), stats, launch args, Router (scene change injected), online
backends wired without network (redaction per remote viewer, seat ownership,
malformed messages, viewer engine placeholders, takeover / restore).
Online over real ENet: `tools/test.sh net` (net/README.md). QA scenarios:
`tools/test.sh scenarios`.
