extends RefCounted
## Step 6 — Slipstream: +2 spaces (+ Garage bonus) when next to or one space
## behind a car on the board. Never increases Speed.

const Movement := preload("res://core/resolve/movement.gd")
const TurnGate := preload("res://core/resolve/turn_gate.gd")
const Flow := preload("res://core/resolve/flow_directive.gd")
const UpgradeEffects := preload("res://core/garage/upgrade_effects.gd")

const BASE_DISTANCE := 2


## Spaces the active car slipstreams: 2, plus the Slipstream boost when
## `boost` is asked for and available. The boost is optional (advanced rules:
## the 2 Spaces "may be increased"); it is never available when it would reach
## the finish line. The plain 2 spaces decide whether slipstreaming is allowed.
static func distance(state: RaceState, boost: bool = true) -> int:
	return BASE_DISTANCE + (boost_amount(state) if boost else 0)


## Extra spaces the Slipstream boost offers this turn (0 when none/unusable).
static func boost_amount(state: RaceState) -> int:
	if state.turn == null or state.turn.slipstream_bonus <= 0 or not _boost_fits(state):
		return 0
	return state.turn.slipstream_bonus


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


## `{"type": "slipstream", "use": bool, "boost"?: bool}` — `boost` (default
## true) applies the optional Slipstream boost when one is available.
static func validate(state: RaceState, p: int, cmd: Dictionary) -> CmdResult:
	var r := TurnGate.check(state, p, RaceStep.SLIPSTREAM)
	if not r.ok:
		return r
	if not cmd.get("use") is bool:
		return CmdResult.fail(&"bad_args")
	if cmd.has("boost") and not cmd["boost"] is bool:
		return CmdResult.fail(&"bad_args")
	return CmdResult.success()


static func apply(state: RaceState, p: int, cmd: Dictionary) -> int:
	var ps := state.player(p)
	var use := bool(cmd["use"])
	var boost := bool(cmd.get("boost", true))
	var spaces := distance(state, boost)
	state.turn.slipstream_used = use
	state.emit({"type": "slipstream", "p": p, "used": use, "distance": spaces if use else 0})
	if use:
		ps.add_stat("slipstreams")
		if spaces > BASE_DISTANCE:
			UpgradeEffects.note_slipstream(state, ps)
		Movement.advance(state, ps, spaces, "slipstream")
	return Flow.FINISH_STEP
