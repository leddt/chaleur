extends RefCounted
## Validates a local match setup and builds the RaceConfig actually used.


## {"error": "" | "track" | "player_count" | "remote_seat", "config": RaceConfig}.
## Players are rebuilt from the seats (names from seats, handicaps kept from
## config.players when the sizes match); laps 0 → the track's default laps.
## [param config] is not modified. [param allow_remote]: online host (REMOTE seats).
static func sync_config(config: RaceConfig, p_seats: Array[SeatInfo], model: TrackModel, allow_remote: bool = false) -> Dictionary:
	if model == null:
		return {"error": "track"}
	if p_seats.is_empty() or p_seats.size() > RaceConfig.MAX_PLAYERS:
		return {"error": "player_count"}
	for s in p_seats:
		if s.is_remote() and not allow_remote:
			return {"error": "remote_seat"}
	var cfg := RaceConfig.from_dict(config.to_dict())
	if not cfg.players.is_empty() and cfg.players.size() != p_seats.size():
		return {"error": "player_count"}
	for i in p_seats.size():
		var handicap := cfg.handicap_of(i) if i < cfg.players.size() else 0
		var entry := {"name": p_seats[i].name, "handicap": handicap}
		if i < cfg.players.size():
			cfg.players[i] = entry
		else:
			cfg.players.append(entry)
	if cfg.laps <= 0:
		cfg.laps = model.default_laps
	return {"error": "", "config": cfg}

