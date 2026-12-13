extends RefCounted
## Bot driving for Session (local engine only). Stateless helpers.


## Waiting players that are bots this device drives.
static func pending_bots(backend: MatchBackend, seats: Array[SeatInfo]) -> Array[int]:
	var out: Array[int] = []
	if backend == null or not backend.drives_bots():
		return out
	for p in backend.pending_players():
		if p < seats.size() and seats[p].is_bot():
			out.append(p)
	return out


## One beat: every waiting bot in simultaneous phases (PLAN, GARAGE_REVIEW),
## else the single waiting bot submits one command. False if nothing was done.
static func pump(backend: MatchBackend, seats: Array[SeatInfo]) -> bool:
	var bots := pending_bots(backend, seats)
	if bots.is_empty():
		return false
	if not backend.phase() in [RacePhase.PLAN, RacePhase.GARAGE_REVIEW]:
		bots = [bots[0]]
	var did := false
	for p in bots:
		if not p in backend.pending_players():
			continue
		var cmd := backend.bot_command(p, seats[p].bot_level)
		if cmd.is_empty():
			push_error("Session: bot %d has no command in %s" % [p, backend.phase()])
			return did
		var r := backend.submit(p, cmd)
		if not r.ok:
			push_error("Session: bot %d command %s refused (%s)" % [p, cmd, r.reason])
			return did
		did = true
	return did
