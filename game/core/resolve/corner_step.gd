extends RefCounted
## Step 7 — Check corners crossed this turn, in crossing order; spin-out when
## the Engine cannot pay the excess.

const Piles := preload("res://core/state/piles.gd")
const Movement := preload("res://core/resolve/movement.gd")

## Stress taken on spin-out in gears 1–2, and in gears 3–4.
const SPIN_STRESS_LOW := 1
const SPIN_STRESS_HIGH := 2


static func skip_reason(state: RaceState) -> String:
	if state.turn.cluttered:
		return "cluttered"
	if pending_crossings(state, state.player(state.turn.player)).is_empty():
		return "no_corner"
	return ""


## Crossings still to check: the car is still past the line (not pushed back
## behind it) and the line is not beyond the finish line.
static func pending_crossings(state: RaceState, p: PlayerState) -> Array[Dictionary]:
	var finish := state.track.finish_progress()
	return state.turn.crossings.filter(func(c: Dictionary) -> bool:
		var k := int(c["progress"])
		return k < p.progress and k < finish)


static func enter(state: RaceState) -> bool:
	var p := state.player(state.turn.player)
	for c in pending_crossings(state, p):
		if not _check(state, p, c):
			break
	return true


## Checks one corner; returns false if the car spun out.
static func _check(state: RaceState, p: PlayerState, crossing: Dictionary) -> bool:
	var corner := state.track.corner_by_number(int(crossing["corner_number"]))
	var limit := corner.limit + state.turn.limit_adjust
	var speed := state.turn.speed()
	var excess := maxi(0, speed - limit)
	var ok := excess <= p.engine.size()
	var paid := Piles.pay_heat(state, p, excess, "corner")
	state.emit({
		"type": "corner", "p": p.id, "corner_number": corner.number, "limit": limit,
		"speed": speed, "excess": excess, "heat_paid": paid, "ok": ok,
	})
	if not ok:
		_spin_out(state, p, corner, int(crossing["progress"]))
	return ok


static func _spin_out(state: RaceState, p: PlayerState, corner: CornerDef, line_progress: int) -> void:
	var gear_before := p.gear
	var wanted := SPIN_STRESS_LOW if gear_before <= 2 else SPIN_STRESS_HIGH
	var given: Array[String] = []
	for _i in mini(wanted, state.stress_reserve.size()):
		given.append(state.stress_reserve.pop_back())
	p.hand.append_array(given)
	var back_to := Movement.landing(state, p, line_progress, Movement.NO_FLOOR)
	state.emit({
		"type": "spin_out", "p": p.id, "corner_number": corner.number, "back_to": back_to,
		"stress": given.size(), "cards": state.cards(given), "gear_before": gear_before,
	})
	Movement.move_back(state, p, line_progress, "spin_out")
	p.gear = PlayerState.MIN_GEAR
	p.add_stat("spin_outs")
	state.emit({"type": "gear_set", "p": p.id, "gear": p.gear, "cause": "spin_out"})
