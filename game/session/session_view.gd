extends Node
## Read side of the Session autoload: signals, state and every query a screen
## needs. `session.gd` extends it with the lifecycle, commands and bot pump.
## Contract: session/README.md.

## A match was started or resumed (screens may now read seats / snapshots).
signal match_started
## Events for this device, already redacted, in engine order. Feed the director.
signal events_published(events: Array[Dictionary])
## Public snapshot (no hand) after every accepted command batch. Only built
## when something is connected.
signal snapshot_changed(snapshot: Dictionary)
## RacePhase changed (e.g. "GARAGE_REVIEW" → "PLAN": leave the garage screen).
signal phase_changed(phase: String)
## The race is over (`race_finished` seen). [param ranking] = player ids.
signal match_ended(ranking: Array[int])
## Asynchronous refusal of a command (online backends only).
signal command_refused(player: int, result: CmdResult)
## Online: a seat changed kind (a bot took over a dropped remote seat, or its
## player came back). Read `seats` again; pump if bots_pending().
signal seats_changed

const LocalBackend := preload("res://session/local_backend.gd")
const MatchStats := preload("res://session/match_stats.gd")
const SaveStore := preload("res://session/save_store.gd")
const SaveCodec := preload("res://session/save_codec.gd")
const BotPump := preload("res://session/bot_pump.gd")

## Viewer id of a snapshot with no private part (`public_snapshot`).
const PUBLIC_VIEWER := -2
## Commands `run_bots` executes at most (a whole race is ~1–3 k).
const BOT_COMMAND_CAP := 50000

## Headless mode: after every start / submit, run bots synchronously until a
## human is needed (tests, tools). Keep false when a director paces the race.
var auto_pump := false
## Write `user://saves/current.json` after each command (only for matches with
## at least one local human; all-bot demos never touch the save).
var autosave := true
## This match wrote (autosave) or loaded (resume) the save: only then may it
## delete it (race finished, end_match, abandon).
var _owns_save := false
## False for throwaway matches (start_local persist=false): never saved.
var _persist := true
## Debug flags from the command line (see README): demo, shots_dir, fast…
var launch_options: Dictionary = {}
## Why the last start_local / resume failed ("" if it did not).
var last_error := ""
var save_store := SaveStore.new()

## Seats of the current match, index = player id. Do not mutate.
var seats: Array[SeatInfo] = []
var track_id := ""

var _backend: MatchBackend
var _track: TrackModel
var _config: RaceConfig
var _stats: MatchStats = MatchStats.new()
var _journal: Array[Dictionary] = []
var _cards: Dictionary = {}
var _phase := ""
var _ranking: Array[int] = []
var _dirty := false
var _in_run := false
## > 0 while a local submit / pump runs (events then flush once, at the end).
var _local_depth := 0

# --- Reading the match -------------------------------------------------------------

func has_match() -> bool:
	return _backend != null


## The match is online (this device hosts it or is a client of it).
func is_online() -> bool:
	return is_host() or is_client()


## This device hosts an online match (RemoteHostBackend).
func is_host() -> bool:
	return _backend != null and _backend.has_signal(&"outgoing") and _backend.drives_bots()


## This device is a client of an online match (ClientBackend: no engine here).
func is_client() -> bool:
	return _backend != null and _backend.has_signal(&"outgoing") and not _backend.drives_bots()


## The backend of the current match (net/ wires online backends). Screens
## never use it.
func match_backend() -> MatchBackend:
	return _backend


## A match is loaded and not finished.
func is_active() -> bool:
	return _backend != null and _phase != RacePhase.FINISHED


func is_finished() -> bool:
	return _backend != null and _phase == RacePhase.FINISHED


func phase() -> String:
	return _phase


## Screen that shows the match now: &"garage" (DRAFT / GARAGE_REVIEW), &"race"
## (PLAN / RESOLVE), &"results" (FINISHED), &"main_menu" without a match.
func entry_route() -> StringName:
	match _phase:
		RacePhase.DRAFT, RacePhase.GARAGE_REVIEW:
			return &"garage"
		RacePhase.PLAN, RacePhase.RESOLVE:
			return &"race"
		RacePhase.FINISHED:
			return &"results"
	return &"main_menu"


func options(player: int) -> Dictionary:
	return _backend.options(player) if _backend != null else {}


## Engine preview (RaceEngine.preview_move); [param slip_boost] picks one
## slipstream boost amount (-1 = the engine's default, the largest).
func preview_move(player: int, extra_speed: int, as_slipstream: bool = false, slip_boost: int = -1) -> Dictionary:
	return _backend.preview_move(player, extra_speed, as_slipstream, slip_boost) if _backend != null else {}


## Snapshot for a viewer of this device (a local human, or OMNISCIENT for a
## spectator/demo device). Use public_snapshot() for shared widgets.
func view_snapshot(viewer: int) -> Dictionary:
	return _backend.snapshot(viewer) if _backend != null else {}


## Snapshot without any hand (`me` absent).
func public_snapshot() -> Dictionary:
	return view_snapshot(PUBLIC_VIEWER)


## Players the race waits on now.
func waiting_for() -> Array[int]:
	return _backend.pending_players() if _backend != null else ([] as Array[int])


## Local humans the race waits on now (whose input the UI must collect).
func waiting_for_local_humans() -> Array[int]:
	var humans := local_humans()
	var out: Array[int] = []
	for p in waiting_for():
		if p in humans:
			out.append(p)
	return out


## Human seats played on this device (= this device's viewers).
func local_humans() -> Array[int]:
	return _backend.device_viewers() if _backend != null else ([] as Array[int])


func seat(p: int) -> SeatInfo:
	return seats[p] if p >= 0 and p < seats.size() else null


## Seat names by player id (for Txt.event).
func names() -> Array[String]:
	var out: Array[String] = []
	for s in seats:
		out.append(s.name)
	return out


func track_model() -> TrackModel:
	return _track


func config() -> RaceConfig:
	return _config


## Per-player stats (MatchStats.KEYS → int), index = player id.
func stats() -> Array[Dictionary]:
	return _stats.all()


func stats_of(p: int) -> Dictionary:
	return _stats.of(p)


## Final ranking (player ids, winner first); empty until the race ends.
func ranking() -> Array[int]:
	return _ranking.duplicate()


## Every event published for this match, in order (journal drawer, late attach).
## After a resume, only the saved tail (SaveCodec.JOURNAL_TAIL events).
func journal() -> Array[Dictionary]:
	return _journal


## Public face of a card id seen in this match ({} if unknown). Pass
## `Session.card_face` to Txt.event to name cards referenced by id.
func card_face(card_id: String) -> Dictionary:
	if _cards.has(card_id):
		return _cards[card_id]
	return _backend.card_face(card_id) if _backend != null else {}
