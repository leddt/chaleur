extends "res://session/session_view.gd"
## Local lifecycle of the Session autoload (start_local, resume, submit, bot
## pump, save) and its signals. Online matches (and `seats_changed`):
## session.gd. Queries: session_view.gd. Contract and pacing rules: session/README.md.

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


# --- Lifecycle -------------------------------------------------------------------

## Starts a race on this device. [param race_config] players are rebuilt from the
## seats (names from seats, handicaps kept from config.players when sizes match);
## `race_config.laps == 0` uses the track's default laps. False + last_error on failure.
## [param persist] false: a throwaway match (mock screens, demos) that never
## writes nor deletes the save, even with a local human seat.
func start_local(race_config: RaceConfig, p_track_id: String, p_seats: Array[SeatInfo], persist: bool = true) -> bool:
	last_error = ""
	var model := TrackLibrary.load(p_track_id)
	var setup := MatchSetup.sync_config(race_config, p_seats, model)
	last_error = str(setup["error"])
	if last_error != "":
		return false
	var cfg: RaceConfig = setup["config"]
	var engine := RaceEngine.create(cfg, model.to_race_track(cfg.laps))
	if engine == null:
		last_error = RaceEngine.config_error(cfg, model.to_race_track(cfg.laps))
		return false
	_open(_local_factory(engine), p_track_id, model, p_seats, cfg)
	_persist = persist
	_stats = MatchStats.new(p_seats.size())
	_publish(_backend.setup_events())
	_after_change()
	return true


## Same race setup again (new seed when [param seed_value] < 0). False if none.
## Online matches cannot restart here (the host uses Net.rematch()).
func restart(seed_value: int = -1) -> bool:
	if _config == null or is_online():
		return false
	var cfg := RaceConfig.from_dict(_config.to_dict())
	cfg.seed = seed_value if seed_value >= 0 else randi()
	var same_seats := seats.duplicate()
	var keep := _persist
	end_match()
	return start_local(cfg, track_id, same_seats, keep)


## Forgets the in-memory match. An unfinished local race stays saved (resume
## later); a finished one's save is deleted, only if this match wrote or
## loaded it (an all-bot or throwaway match never touches the player's save).
func end_match() -> void:
	if _backend == null:
		return
	if is_finished() and _owns_save:
		save_store.delete()
	_owns_save = false
	_backend.close()
	for c: Dictionary in get_incoming_connections():
		var sig: Signal = c["signal"]
		if sig.get_object() == _backend:
			sig.disconnect(c["callable"])
	_backend = null
	_track = null
	_phase = ""


## Quits the match for good: deletes the save (if this match owns it, or when
## no match is open), then end_match().
func abandon() -> void:
	if _owns_save or _backend == null:
		save_store.delete()
	end_match()


# --- Save / resume -----------------------------------------------------------------

func has_save() -> bool:
	return not save_summary().is_empty()


## {track_id, names: Array, round, phase, saved_at (unix s)} of the save, {} if none.
func save_summary() -> Dictionary:
	return SaveCodec.summary(save_store.read())


## Loads the saved race. False + last_error ("no_save", "save_invalid", "track").
## A corrupt save is deleted.
func resume() -> bool:
	last_error = ""
	var data := save_store.read()
	if data.is_empty():
		last_error = "no_save" if not save_store.exists() else "save_invalid"
		save_store.delete()
		return false
	var loaded := SaveCodec.decode(data)
	if loaded.is_empty():
		last_error = "save_invalid"
		save_store.delete()
		return false
	var model := TrackLibrary.load(str(loaded["track_id"]))
	if model == null:
		last_error = "track"
		return false
	var engine: RaceEngine = loaded["engine"]
	_open(_local_factory(engine), str(loaded["track_id"]), model, loaded["seats"], engine.state.config)
	_owns_save = true
	_persist = true
	_stats = loaded["stats"]
	_journal = loaded["journal"]
	_after_change()
	return true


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
	var data := SaveCodec.encode(_backend.save_data(), track_id, seats, _stats, _journal)
	if not data.is_empty():
		save_store.write(data)
		_owns_save = true
