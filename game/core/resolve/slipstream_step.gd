extends RefCounted
## Step 6 — Slipstream: +2 spaces (+ Garage bonus) when next to or one space
## behind a car on the board. Never increases Speed.

const Movement := preload("res://core/resolve/movement.gd")
const TurnGate := preload("res://core/resolve/turn_gate.gd")
const Flow := preload("res://core/resolve/flow_directive.gd")
const UpgradeEffects := preload("res://core/garage/upgrade_effects.gd")

const BASE_DISTANCE := 2


## Spaces the active car slipstreams: 2 + the Slipstream boost, or the plain 2
## when the boost would reach the finish line (the boost is optional, the
## plain 2 spaces decide whether slipstreaming is allowed at all).
static func distance(state: RaceState) -> int:
	return BASE_DISTANCE + (state.turn.slipstream_bonus if _boost_fits(state) else 0)


static func _boost_fits(state: RaceState) -> bool:
	var p := state.player(state.turn.player)
	var to := p.progress + BASE_DISTANCE + state.turn.slipstream_bonus
	return to < state.track.finish_progress()


static func skip_reason(state: RaceState) -> String:
	if state.turn.cluttered:
		return "cluttered"
	var p := state.player(state.turn.player)
	var finish := state.track.finish_progress()
	if p.progress >= finish:
		return "finished"
	if not has_car_to_follow(state, p):
		return "no_car_ahead"
	if p.progress + BASE_DISTANCE >= finish:
		return "would_cross_finish"
	return ""


## Another car on the board in the same space or exactly one space ahead
## (lap-agnostic: compares spaces, not progress).
static func has_car_to_follow(state: RaceState, p: PlayerState) -> bool:
	var here := state.track.space_of(p.progress)
	var ahead := state.track.space_of(p.progress + 1)
	for other in state.on_board():
		if other.id == p.id:
			continue
		var space := state.track.space_of(other.progress)
		if space == here or space == ahead:
			return true
	return false


static func enter(_state: RaceState) -> bool:
	return false


## `{"type": "slipstream", "use": bool}`.
static func validate(state: RaceState, p: int, cmd: Dictionary) -> CmdResult:
	var r := TurnGate.check(state, p, RaceStep.SLIPSTREAM)
	if not r.ok:
		return r
	if not cmd.get("use") is bool:
		return CmdResult.fail(&"bad_args")
	return CmdResult.success()


static func apply(state: RaceState, p: int, cmd: Dictionary) -> int:
	var ps := state.player(p)
	var use := bool(cmd["use"])
	state.turn.slipstream_used = use
	state.emit({"type": "slipstream", "p": p, "used": use, "distance": distance(state) if use else 0})
	if use:
		ps.add_stat("slipstreams")
		var spaces := distance(state)
		if spaces > BASE_DISTANCE:
			UpgradeEffects.note_slipstream(state, ps)
		Movement.advance(state, ps, spaces, "slipstream")
	return Flow.FINISH_STEP
