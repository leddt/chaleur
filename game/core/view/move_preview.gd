extends RefCounted
## Read-only movement forecast for UI hints (Plan screen ghost car, Slipstream ghost).

const Movement := preload("res://core/resolve/movement.gd")
const SlipstreamStep := preload("res://core/resolve/slipstream_step.gd")
const RevealStep := preload("res://core/resolve/reveal_step.gd")
const Speed := preload("res://core/resolve/speed.gd")


## Where `p` would land moving `extra` more spaces from its current position.
## During its own turn the Speed already gained counts; before the reveal move
## (REVEAL sub-steps) the revealed cards' Speed is still to cover and counts
## too. `extra` adds to Speed unless `as_slipstream` (then `extra` is ignored:
## the slipstream distance is used, plus `slip_boost` extra spaces; -1 = largest available boost).
static func preview(state: RaceState, p: int, extra: int, as_slipstream: bool, slip_boost: int = -1) -> Dictionary:
	var ps := state.player(p)
	var in_turn := state.turn != null and state.turn.player == p
	var speed := state.turn.speed() if in_turn else 0
	var distance := maxi(0, extra)
	if as_slipstream:
		distance = SlipstreamStep.distance(state, slip_boost) if in_turn else SlipstreamStep.BASE_DISTANCE
	else:
		if in_turn:
			distance += _unmoved_reveal_speed(state, ps)
		speed += distance
	var to := Movement.landing(state, ps, ps.progress + distance, ps.progress)
	var lines: Array[int] = []
	if in_turn:
		for c in state.turn.crossings:
			lines.append(int(c["progress"]))
	for c in state.track.corner_between(ps.progress, int(to["progress"])):
		if not int(c["progress"]) in lines:
			lines.append(int(c["progress"]))
	var limit_adjust := state.turn.limit_adjust if in_turn else 0
	var result := _corners(state, ps, lines, int(to["progress"]), speed, limit_adjust)
	result.merge({
		"from": ps.position(), "to": to, "distance": distance, "speed": speed,
		"blocked": int(to["progress"]) != ps.progress + distance,
		"finish": int(to["progress"]) >= state.track.finish_progress(),
	})
	return result


static func _corners(
	state: RaceState, ps: PlayerState, lines: Array[int], landed: int, speed: int, adjust: int
) -> Dictionary:
	var out: Array[Dictionary] = []
	var heat := 0
	var spin := 0
	for k in lines:
		if k >= landed or k >= state.track.finish_progress():
			continue
		var corner := state.track.corner_at(state.track.space_of(k))
		var limit := corner.limit + adjust
		var excess := maxi(0, speed - limit)
		out.append({"corner_number": corner.number, "limit": limit, "speed": speed, "excess": excess})
		if spin == 0 and heat + excess > ps.engine.size():
			spin = corner.number
		elif spin == 0:
			heat += excess
	if spin != 0:
		heat = ps.engine.size()
	return {"corners": out, "heat": heat, "spin_out": spin != 0, "spin_corner": spin}


## Speed of the revealed cards while the reveal move has not happened yet
## (cards with no value yet, such as unchosen multi-speed cards, count 0).
static func _unmoved_reveal_speed(state: RaceState, ps: PlayerState) -> int:
	if state.step != RaceStep.REVEAL or state.turn.reveal_stage >= RevealStep.STAGE_MOVE:
		return 0
	var total := 0
	for id in ps.play:
		total += maxi(0, Speed.card_value(state, id))
	return total
