extends "res://session/session_match.gd"
## Local lifecycle of the Session autoload: start_local, restart, end_match,
## abandon, save summary and resume. Signals, commands, bot pump and autosave:
## session_match.gd. Online matches (and `seats_changed`): session.gd.
## Queries: session_view.gd. Contract and pacing rules: session/README.md.


# --- Lifecycle -------------------------------------------------------------------

## Starts a race on this device. [param race_config] players are rebuilt from the
## seats (names from seats, handicaps kept from config.players when sizes match);
## `race_config.laps == 0` uses the track's default laps. False + last_error on failure.
## [param persist] false: a throwaway match (mock screens, demos) that never
## writes nor deletes the save, even with a local human seat.
func start_local(race_config: RaceConfig, p_track_id: String, p_seats: Array[SeatInfo], persist: bool = true) -> bool:
	var picked := MatchTrack.for_start(p_track_id)
	last_error = str(picked["error"])
	if last_error != "":
		return false
	return _start_on(race_config, p_track_id, picked["model"], p_seats, persist)


## start_local on an already built [param model] (restart keeps the match's
## track even if its file changed or vanished since).
func _start_on(race_config: RaceConfig, p_track_id: String, model: TrackModel, p_seats: Array[SeatInfo], persist: bool) -> bool:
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
	var model := _track
	var same_id := track_id
	end_match()
	if model == null:   # after end_match(): back to the library
		return start_local(cfg, same_id, same_seats, keep)
	last_error = ""
	return _start_on(cfg, same_id, model, same_seats, keep)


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


## Loads the saved race. False + last_error ("no_save", "save_invalid",
## "track", "track_missing": a player track whose file was deleted and that
## the save does not embed; the save is kept). A corrupt save is deleted.
func resume() -> bool:
	last_error = ""
	var data := save_store.read()
	if data.is_empty():
		last_error = "no_save" if not save_store.exists() else "save_invalid"
		save_store.delete()
		return false
	if open_save_data(data, true):
		return true
	if last_error == "save_invalid":
		save_store.delete()
	return false


## Opens a match from save contents ([param data]: SaveCodec.encode shape)
## without reading the disk: resume() and the QA scenarios
## (session/scenarios/). [param persist] false: a throwaway match that never
## writes nor deletes the save. False + last_error ("save_invalid", "track",
## "track_missing").
func open_save_data(data: Dictionary, persist: bool = false) -> bool:
	last_error = ""
	var loaded := SaveCodec.decode(data)
	if loaded.is_empty():
		last_error = "save_invalid"
		return false
	var picked := MatchTrack.for_resume(str(loaded["track_id"]), loaded["track_doc"])
	last_error = str(picked["error"])
	if last_error != "":
		return false
	var model: TrackModel = picked["model"]
	var engine: RaceEngine = loaded["engine"]
	_open(_local_factory(engine), str(loaded["track_id"]), model, loaded["seats"], engine.state.config)
	_owns_save = persist
	_persist = persist
	_stats = loaded["stats"]
	_journal = loaded["journal"]
	SaveCodec.remember_cards(_cards, _journal)
	_ranking.assign(engine.state.hall_of_fame if engine.state.phase == RacePhase.FINISHED else [])
	_after_change()
	return true
