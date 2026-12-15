extends RefCounted
## Drives the RESOLVE phase: turns in frozen order, steps 3–9 for each, one
## `step` event per step (active / skipped + reason / done). Advances on its
## own until a step needs input or the round ends.

const RoundFlow := preload("res://core/resolve/round_flow.gd")
const RevealStep := preload("res://core/resolve/reveal_step.gd")
const AdrenalineStep := preload("res://core/resolve/adrenaline_step.gd")
const ReactStep := preload("res://core/resolve/react_step.gd")
const SlipstreamStep := preload("res://core/resolve/slipstream_step.gd")
const CornerStep := preload("res://core/resolve/corner_step.gd")
const DiscardStep := preload("res://core/resolve/discard_step.gd")
const ReplenishStep := preload("res://core/resolve/replenish_step.gd")


## Enters RESOLVE after the plans were revealed and runs until input is needed.
static func start_resolve(state: RaceState) -> void:
	state.phase = RacePhase.RESOLVE
	state.turn_index = 0
	state.turn = null
	state.step = ""
	state.awaiting = false
	run(state)


## Advances through turns and steps until a step waits or the round ends.
static func run(state: RaceState) -> void:
	while state.phase == RacePhase.RESOLVE and not state.awaiting:
		if state.turn == null:
			if state.turn_index >= state.turn_order.size():
				RoundFlow.end_round(state)
				return
			_start_turn(state)
		elif state.step.is_empty():
			_end_turn(state)
		else:
			_enter_step(state)


## The current step got its final input: emit `done` and keep going.
static func finish_step(state: RaceState) -> void:
	_complete_step(state)
	run(state)


## Re-enters the current (multi-stage) step after a sub-step got its input.
static func continue_step(state: RaceState) -> void:
	state.awaiting = false
	if _call_enter(state, state.step):
		_complete_step(state)
	else:
		state.awaiting = true
	run(state)


static func _start_turn(state: RaceState) -> void:
	var id := state.turn_order[state.turn_index]
	var p := state.player(id)
	var t := TurnState.new()
	t.player = id
	t.cluttered = p.cluttered
	p.cluttered = false
	t.adrenaline = id in state.adrenaline
	t.cooldown_max = PlayerState.GEAR_COOLDOWN[p.gear - 1] + (1 if t.adrenaline else 0)
	state.turn = t
	state.step = RaceStep.ORDER[0]
	state.emit({"type": "turn_started", "p": id, "index": state.turn_index, "count": state.turn_order.size()})


static func _end_turn(state: RaceState) -> void:
	state.turn = null
	state.turn_index += 1


static func _enter_step(state: RaceState) -> void:
	var p := state.turn.player
	var reason := _skip_reason(state, state.step)
	if not reason.is_empty():
		state.emit({"type": "step", "p": p, "step": state.step, "status": "skipped", "reason": reason})
		_after_step(state)
		return
	state.emit({"type": "step", "p": p, "step": state.step, "status": "active"})
	if _call_enter(state, state.step):
		_complete_step(state)
	else:
		state.awaiting = true


static func _complete_step(state: RaceState) -> void:
	state.awaiting = false
	state.emit({"type": "step", "p": state.turn.player, "step": state.step, "status": "done"})
	_after_step(state)


## Post-step hook, then moves to the next step ("" after the last one).
static func _after_step(state: RaceState) -> void:
	if state.step == RaceStep.CORNER:
		_confirm_finish(state)
	var i := RaceStep.ORDER.find(state.step)
	state.step = RaceStep.ORDER[i + 1] if i + 1 < RaceStep.ORDER.size() else ""


## A car is finished only if it is still past the line after the corner check.
static func _confirm_finish(state: RaceState) -> void:
	var p := state.player(state.turn.player)
	p.stats["max_speed"] = maxi(int(p.stats["max_speed"]), state.turn.speed())
	if not p.finished and p.progress >= state.track.finish_progress():
		p.finished = true
		p.finish_round = state.round_number
		state.emit({"type": "finish_crossed", "p": p.id})


static func _skip_reason(state: RaceState, step: String) -> String:
	match step:
		RaceStep.REVEAL:
			return RevealStep.skip_reason(state)
		RaceStep.ADRENALINE:
			return AdrenalineStep.skip_reason(state)
		RaceStep.REACT:
			return ReactStep.skip_reason(state)
		RaceStep.SLIPSTREAM:
			return SlipstreamStep.skip_reason(state)
		RaceStep.CORNER:
			return CornerStep.skip_reason(state)
		RaceStep.DISCARD:
			return DiscardStep.skip_reason(state)
		RaceStep.REPLENISH:
			return ReplenishStep.skip_reason(state)
	return ""


## Runs the step handler; true when the step completed without input.
static func _call_enter(state: RaceState, step: String) -> bool:
	match step:
		RaceStep.REVEAL:
			return RevealStep.enter(state)
		RaceStep.ADRENALINE:
			return AdrenalineStep.enter(state)
		RaceStep.REACT:
			return ReactStep.enter(state)
		RaceStep.SLIPSTREAM:
			return SlipstreamStep.enter(state)
		RaceStep.CORNER:
			return CornerStep.enter(state)
		RaceStep.DISCARD:
			return DiscardStep.enter(state)
		RaceStep.REPLENISH:
			return ReplenishStep.enter(state)
	return true
