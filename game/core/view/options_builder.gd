extends RefCounted
## Builds `RaceEngine.options(player)`: everything a UI or bot needs to know
## about what `player` can do right now, with a reason for each disabled action.
## The shape is documented in core/README.md.

const Commands := preload("res://core/commands.gd")
const PlanCmds := preload("res://core/plan/plan_cmds.gd")
const PlanRules := preload("res://core/plan/plan_rules.gd")
const SlipstreamStep := preload("res://core/resolve/slipstream_step.gd")
const DiscardStep := preload("res://core/resolve/discard_step.gd")
const Draft := preload("res://core/garage/draft.gd")
const GarageOptions := preload("res://core/view/garage_options.gd")


static func build(state: RaceState, p: int) -> Dictionary:
	var d := {
		"phase": state.phase, "step": state.step, "sub_step": state.sub_step,
		"round": state.round_number, "active": state.active(),
		"waiting": _waiting(state, p), "actions": _actions(state, p),
		"discardable": [], "mandatory_left": [],
		"garage": GarageOptions.build(state, p),
	}
	if state.phase == RacePhase.PLAN and state.player(p).racing():
		d["plan"] = _plan(state, state.player(p))
	if state.active() == p:
		d["turn"] = _turn(state)
		d["mandatory_left"] = state.turn.mandatory_left()
		if state.step == RaceStep.DISCARD and state.awaiting:
			d["discardable"] = DiscardStep.discardable(state, state.player(p))
	return d


static func _waiting(state: RaceState, p: int) -> bool:
	match state.phase:
		RacePhase.DRAFT, RacePhase.GARAGE_REVIEW:
			return p in Draft.pending(state)
		RacePhase.PLAN:
			var ps := state.player(p)
			return ps.racing() and not ps.planned
		RacePhase.RESOLVE:
			return state.awaiting and state.active() == p
	return false


static func _actions(state: RaceState, p: int) -> Dictionary:
	var a := {}
	a["plan"] = PlanCmds.can_plan(state, p).to_option()
	a["draft_pick"] = Draft.can_pick(state, p).to_option()
	a["garage_ready"] = Draft.can_ready(state, p).to_option()
	a["unplan"] = Commands.validate(state, p, {"type": "unplan"}).to_option()
	a["boost"] = Commands.validate(state, p, {"type": "boost"}).to_option()
	a["adrenaline"] = Commands.validate(state, p, {"type": "adrenaline"}).to_option()
	a["end_react"] = Commands.validate(state, p, {"type": "end_react"}).to_option()
	a["discard"] = Commands.validate(state, p, {"type": "discard", "cards": []}).to_option()
	var in_turn := state.active() == p
	var cooldown := Commands.validate(state, p, {"type": "cooldown"})
	var heat_cards: Array[String] = []
	if in_turn:
		heat_cards = PlanRules.heat_in_hand(state, state.player(p))
	a["cooldown"] = cooldown.to_option({
		"left": state.turn.cooldown_left() if in_turn else 0,
		"max": state.turn.cooldown_max if in_turn else 0,
		"cards": heat_cards,
	})
	var slip := Commands.validate(state, p, {"type": "slipstream", "use": true})
	a["slipstream"] = slip.to_option({
		"distance": SlipstreamStep.distance(state) if in_turn else 0,
		"base_distance": SlipstreamStep.BASE_DISTANCE,
		"boost": SlipstreamStep.max_boost(state) if in_turn else 0,
		"boost_choices": SlipstreamStep.boost_choices(state) if in_turn else [],
	})
	return a


static func _plan(state: RaceState, p: PlayerState) -> Dictionary:
	var gears: Array[Dictionary] = []
	for g in range(PlayerState.MIN_GEAR, PlayerState.MAX_GEAR + 1):
		var reason := PlanRules.gear_reason(p, g)
		var entry := {
			"gear": g, "ok": reason == &"", "cost": maxi(0, PlanRules.shift_cost(p.gear, g)),
			"cards_required": PlanRules.cards_required(state, p, g),
			"cluttered": PlanRules.is_cluttered(state, p, g),
		}
		if reason != &"":
			entry["reason"] = String(reason)
		gears.append(entry)
	return {
		"current_gear": p.gear, "planned": p.planned, "gears": gears,
		"playable": PlanRules.playable_in_hand(state, p),
		"heat_cards": PlanRules.heat_in_hand(state, p),
	}


static func _turn(state: RaceState) -> Dictionary:
	var t := state.turn
	return {
		"speed": t.speed(), "cluttered": t.cluttered, "adrenaline": t.adrenaline,
		"adrenaline_used": t.adrenaline_used, "boost_used": t.boost_used,
		"slipstream_used": t.slipstream_used, "limit_adjust": t.limit_adjust,
		"symbols_used": t.symbols_used.size(),
	}
