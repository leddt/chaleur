extends "res://session/session_view.gd"
## Match plumbing of the Session autoload: signals, commands, bot pump,
## event publishing and autosave. Lifecycle (start / restart / end / resume):
## session_local.gd; online matches: session.gd; queries: session_view.gd.
## Contract and pacing rules: session/README.md.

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

const MatchSetup := preload("res://session/match_setup.gd")
const MatchTrack := preload("res://session/match_track.gd")

## This match wrote (autosave) or loaded (resume) the save: only then may it
## delete it (race finished, end_match, abandon).
var _owns_save := false
## False for throwaway matches (start_local persist=false): never saved.
var _persist := true
## Events arrived since the last snapshot_changed.
var _dirty := false
## run_bots is running (nested pumps flush once, at the end).
var _in_run := false
## > 0 while a local submit / pump runs (events then flush once, at the end).
var _local_depth := 0


# --- Commands & bots ---------------------------------------------------------------

## Submits [param cmd] for [param player]. Accepted events are published
## (events_published) before this returns; result.events = this device's copy.
func submit(player: int, cmd: Dictionary) -> CmdResult:
	if _backend == null:
		return CmdResult.fail(&"no_match")
	_local_depth += 1
	var r := _backend.submit(player, cmd)
	_local_depth -= 1
	if r.ok:
		_after_change()
	return r


## Dry run of submit (no events).
func check(player: int, cmd: Dictionary) -> CmdResult:
	return _backend.check(player, cmd) if _backend != null else CmdResult.fail(&"no_match")


## True when the race waits on at least one bot this device drives.
func bots_pending() -> bool:
	return _backend != null and not BotPump.pending_bots(_backend, seats).is_empty()


## One bot beat: in PLAN / GARAGE_REVIEW every waiting bot submits (plans are
## simultaneous); otherwise the single waiting bot plays one command.
## Returns false when no bot had anything to do. See README "Pacing".
func pump() -> bool:
	if _backend == null:
		return false
	_local_depth += 1
	var did := BotPump.pump(_backend, seats)
	_local_depth -= 1
	if did and not _in_run:
		_after_change()
	return did


## Alias of [method pump] (one bot step).
func step_bot() -> bool:
	return pump()


## Headless: pumps until no bot is waiting (or the cap). Returns beats run.
func run_bots(max_beats: int = BOT_COMMAND_CAP) -> int:
	var outer := not _in_run
	_in_run = true
	var n := 0
	_local_depth += 1
	while n < max_beats and _backend != null and BotPump.pump(_backend, seats):
		n += 1
	_local_depth -= 1
	_in_run = not outer
	if outer:
		_flush()
	return n


## Forgets the in-memory match (session_local.gd: save ownership, backend).
func end_match() -> void:
	pass


# --- Internals -----------------------------------------------------------------------

func _local_factory(engine: RaceEngine) -> Callable:
	return func(humans: Array[int]) -> MatchBackend: return LocalBackend.new(engine, humans)


## Opens a match: [param make_backend] (humans: Array[int]) -> MatchBackend is
## called once `seats` holds the new seats.
func _open(make_backend: Callable, p_track_id: String, model: TrackModel, p_seats: Array, cfg: RaceConfig) -> void:
	end_match()
	seats.clear()
	var humans: Array[int] = []
	for s: SeatInfo in p_seats:
		if s.is_human():
			humans.append(seats.size())
		seats.append(s.duplicate_seat())
	track_id = p_track_id
	_track = model
	_config = RaceConfig.from_dict(cfg.to_dict())
	_journal = []
	_cards = {}
	_ranking = []
	_backend = make_backend.call(humans)
	_backend.events_published.connect(_on_backend_events)
	_backend.command_refused.connect(_on_backend_refused)
	_phase = _backend.phase()
	_dirty = true
	match_started.emit()


## Events published outside a local submit / pump (online: a remote command
## on the host, a host batch on a client) also flush and run auto_pump.
func _on_backend_events(events: Array[Dictionary]) -> void:
	_publish(events)
	if _local_depth == 0:
		_after_change()


func _on_backend_refused(player: int, result: CmdResult) -> void:
	command_refused.emit(player, result)


func _publish(events: Array[Dictionary]) -> void:
	_stats.add_events(events)
	SaveCodec.remember_cards(_cards, events)
	_journal.append_array(events)
	_dirty = true
	var finished := false
	for ev in events:
		if str(ev.get("type", "")) == "race_finished":
			_ranking.assign(ev.get("ranking", []))
			finished = true
	events_published.emit(events)
	var now := _backend.phase()
	if now != _phase:
		_phase = now
		phase_changed.emit(now)
	if finished:
		if _owns_save:
			save_store.delete()
			_owns_save = false
		match_ended.emit(_ranking.duplicate())


func _after_change() -> void:
	if _in_run:
		return
	if auto_pump:
		run_bots()  # flushes
	else:
		_flush()


func _flush() -> void:
	if _dirty and _backend != null:
		_dirty = false
		if snapshot_changed.get_connections().size() > 0:
			snapshot_changed.emit(public_snapshot())
		_autosave()


func _autosave() -> void:
	if not autosave or not _persist or _backend == null or local_humans().is_empty() or is_finished():
		return
	var data := SaveCodec.encode(_backend.save_data(), track_id, seats, _stats, _journal,
			MatchTrack.document_of(track_id, _track))
	if not data.is_empty():
		save_store.write(data)
		_owns_save = true
