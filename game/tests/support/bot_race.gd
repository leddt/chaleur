extends RefCounted
## Runs all-bot races through the public engine API (BotDriver) and checks
## the race invariants after every command (tests only).

const ROUND_CAP := 80
const COMMAND_CAP := 20000
## Viewer snapshots are checked for leaked hands every this many commands.
const LEAK_CHECK_EVERY := 9

## Real track shapes (play indices): `[space_count, [[corner_id, limit], …]]`.
const LIMOILOU: Array = [69, [[11, 7], [32, 3], [48, 3], [56, 2]]]
const ORSAINVILLE: Array = [60, [[19, 2], [26, 4], [38, 3], [46, 4], [11, 5]]]


static func track(shape: Array, laps: int) -> RaceTrack:
	return RaceTrack.simple(int(shape[0]), shape[1], laps)


## Config with `players` cars; `garage` is "off", "regular", "advanced" or "quick".
static func config(players: int, laps: int, seed_value: int, garage: String = "off") -> RaceConfig:
	var names: Array[String] = []
	for i in players:
		names.append("Bot%d" % i)
	var c := RaceConfig.make(names, laps, seed_value)
	if garage != "off":
		c.garage = {
			"enabled": true, "regular": garage != "advanced", "advanced": garage == "advanced",
			"quick_start": garage == "quick",
		}
	return c


## Plays `e` to the end with `levels[p]` per player. Returns
## `{"finished", "rounds", "events", "violations": Array[String], "spin_outs": [per player]}`.
static func run(e: RaceEngine, levels: Array[int]) -> Dictionary:
	var events: Array[Dictionary] = e.setup_events()
	var violations: Array[String] = []
	var baseline: Dictionary = {}
	var n := 0
	while e.state.phase != RacePhase.FINISHED and n < COMMAND_CAP and e.state.round_number <= ROUND_CAP:
		if baseline.is_empty() and not e.state.phase in [RacePhase.DRAFT, RacePhase.GARAGE_REVIEW]:
			baseline = _counts(e)
		var pending := e.pending_players()
		if pending.is_empty():
			violations.append("nobody pending in %s" % e.state.phase)
			break
		# Every pending player must have a legal command; simultaneous ones
		# (plans, garage_ready) are then submitted in turn.
		var batch: Array[Dictionary] = []
		for p in pending:
			var cmd := BotDriver.decide(e, p, levels[p])
			var verdict := e.check(p, cmd)
			if cmd.is_empty() or not verdict.ok:
				violations.append("p%d %s/%s: %s -> %s" % [p, e.state.step, e.state.sub_step, cmd, verdict.reason])
			else:
				batch.append({"p": p, "cmd": cmd})
		if batch.size() != pending.size():
			break
		for item in batch:
			var r := e.submit(int(item["p"]), item["cmd"])
			if not r.ok:
				violations.append("p%d rejected %s: %s" % [item["p"], item["cmd"], r.reason])
				break
			events.append_array(r.events)
			violations.append_array(_check_events(r.events))
			if not baseline.is_empty():
				violations.append_array(_check_state(e, baseline))
			if n % LEAK_CHECK_EVERY == 0:
				violations.append_array(_check_leaks(e))
			n += 1
		if not violations.is_empty():
			break
	if e.state.phase == RacePhase.FINISHED:
		violations.append_array(_check_ranks(e))
	var spins: Array[int] = []
	for p in e.state.players:
		spins.append(int(p.stats["spin_outs"]))
	return {
		"finished": e.state.phase == RacePhase.FINISHED, "rounds": e.state.round_number,
		"events": events, "violations": violations, "spin_outs": spins,
	}


## Per player: own cards (reserve Stress excluded) and Heat cards; plus the
## reserve Stress cards anywhere.
static func _counts(e: RaceEngine) -> Dictionary:
	var own: Array[int] = []
	var heat: Array[int] = []
	var reserve := e.state.stress_reserve.size()
	for p in e.state.players:
		var ids := _all_cards(p)
		var reserve_held := ids.filter(func(id: String) -> bool: return id.begins_with("r_")).size()
		reserve += reserve_held
		own.append(ids.size() - reserve_held)
		heat.append(ids.filter(func(id: String) -> bool: return e.state.def_of(id).is_heat()).size())
	return {"own": own, "heat": heat, "reserve": reserve}


static func _all_cards(p: PlayerState) -> Array[String]:
	return p.engine + p.hand + p.deck + p.discard + p.play


static func _check_state(e: RaceEngine, baseline: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var now := _counts(e)
	for key in ["own", "heat", "reserve"]:
		if str(now[key]) != str(baseline[key]):
			out.append("%s cards changed: %s -> %s" % [key, baseline[key], now[key]])
	var taken := {}
	for p in e.state.on_board():
		var key := "%d:%d" % [e.state.track.space_of(p.progress), p.spot]
		if taken.has(key):
			out.append("cars %d and %d share %s" % [taken[key], p.id, key])
		taken[key] = p.id
		if p.gear < 1 or p.gear > 4:
			out.append("p%d gear %d" % [p.id, p.gear])
	return out


static func _check_events(events: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for ev in events:
		if not ev.get("type") is String or str(ev["type"]).is_empty():
			out.append("event without type: %s" % ev)
	return out


## No viewer snapshot names a card held in another player's hand (the public
## Garage draft record is left out: drafted cards were picked face up).
static func _check_leaks(e: RaceEngine) -> Array[String]:
	var out: Array[String] = []
	for viewer in e.state.players.size():
		var snap := e.snapshot(viewer)
		snap.erase("garage")
		var text := JSON.stringify(snap)
		for other in e.state.players:
			if other.id == viewer:
				continue
			for id in other.hand:
				if text.contains("\"%s\"" % id):
					out.append("viewer %d sees %s in p%d's hand" % [viewer, id, other.id])
	return out


static func _check_ranks(e: RaceEngine) -> Array[String]:
	var ranks: Array[int] = []
	for p in e.state.players:
		ranks.append(p.rank)
	ranks.sort()
	var expected: Array[int] = []
	for i in e.state.players.size():
		expected.append(i + 1)
	return [] if ranks == expected else ["ranks %s" % [ranks]]
