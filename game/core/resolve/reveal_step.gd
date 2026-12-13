extends RefCounted
## Step 3 — Reveal & Move. Runs as a list of stages; a stage may stop to wait
## for input (Garage sub-steps REVEAL_COSTS / REVEAL_CHOICE) and the step resumes
## from `turn.reveal_stage` when re-entered.

const Piles := preload("res://core/state/piles.gd")
const Movement := preload("res://core/resolve/movement.gd")
const Speed := preload("res://core/resolve/speed.gd")
const RevealGarage := preload("res://core/garage/reveal_garage.gd")

const STAGE_REVEAL_CARDS := 0
const STAGE_STRESS := 1
const STAGE_PLUS := 2
const STAGE_COSTS := 3
const STAGE_MANDATORY := 4
const STAGE_CHOICE := 5
const STAGE_MOVE := 6
const STAGE_COUNT := 7


static func skip_reason(_state: RaceState) -> String:
	return ""


## Runs the remaining stages. Returns true when the step is complete.
static func enter(state: RaceState) -> bool:
	while state.turn.reveal_stage < STAGE_COUNT:
		if not _run_stage(state, state.turn.reveal_stage):
			return false
		state.turn.reveal_stage += 1
	return true


## Ends a REVEAL sub-step that got its last input (emits its `done`).
static func finish_sub_step(state: RaceState) -> void:
	state.emit({"type": "step", "p": state.turn.player, "step": state.sub_step, "status": "done"})
	state.sub_step = ""


static func _run_stage(state: RaceState, stage: int) -> bool:
	var p := state.player(state.turn.player)
	match stage:
		STAGE_REVEAL_CARDS:
			_reveal_cards(state, p)
		STAGE_STRESS:
			_resolve_stress(state, p)
		STAGE_PLUS:
			RevealGarage.resolve_plus(state, p)
		STAGE_COSTS:
			if not RevealGarage.settle_costs(state, p):
				return _wait(state, RaceStep.REVEAL_COSTS)
		STAGE_MANDATORY:
			RevealGarage.resolve_mandatory(state, p)
		STAGE_CHOICE:
			if not RevealGarage.pending_choices(state, p).is_empty():
				return _wait(state, RaceStep.REVEAL_CHOICE)
		STAGE_MOVE:
			_move(state, p)
	return true


## Opens a REVEAL sub-step waiting for input.
static func _wait(state: RaceState, sub_step: String) -> bool:
	if state.sub_step != sub_step:
		state.sub_step = sub_step
		state.emit({"type": "step", "p": state.turn.player, "step": sub_step, "status": "active"})
	return false


static func _reveal_cards(state: RaceState, p: PlayerState) -> void:
	p.play_revealed = true
	state.emit({"type": "cards_revealed", "p": p.id, "cards": state.cards(p.play)})
	if state.turn.cluttered:
		state.emit({"type": "cluttered", "p": p.id})
		p.gear = PlayerState.MIN_GEAR
		state.emit({"type": "gear_set", "p": p.id, "gear": p.gear, "cause": "cluttered"})
		state.turn.reveal_stage = STAGE_COUNT
		return
	RevealGarage.register_play(state, p)


## Each Stress card flips until a basic Speed card (before Adrenaline/React).
static func _resolve_stress(state: RaceState, p: PlayerState) -> void:
	var stress := p.play.filter(func(id: String) -> bool: return state.def_of(id).is_stress())
	for id: String in stress:
		var found := Piles.flip_until_speed(state, p, "stress", id)
		if not found.is_empty():
			state.turn.symbols_used.append({"source": id, "kind": CardKind.STRESS})


## Sums the Speed of the play area (printed or chosen values) and moves the car.
static func _move(state: RaceState, p: PlayerState) -> void:
	for id in p.play:
		var value := Speed.card_value(state, id)
		if value >= 0:
			state.turn.speed_parts.append({"source": id, "value": value})
	Speed.emit_total(state, p)
	Movement.advance(state, p, state.turn.speed(), "reveal")
