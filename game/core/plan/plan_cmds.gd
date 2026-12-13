extends RefCounted
## `plan` / `unplan` commands (steps 1–2, secret and simultaneous) and the
## reveal of all plans once the last one is in.

const PlanRules := preload("res://core/plan/plan_rules.gd")
const Piles := preload("res://core/state/piles.gd")
const Flow := preload("res://core/resolve/flow_directive.gd")


## Whether `p` may submit a plan now (ignoring its content).
static func can_plan(state: RaceState, p: int) -> CmdResult:
	if state.phase != RacePhase.PLAN:
		return CmdResult.fail(&"wrong_phase")
	var ps := state.player(p)
	if not ps.racing():
		return CmdResult.fail(&"finished")
	if ps.planned:
		return CmdResult.fail(&"already_planned")
	return CmdResult.success()


## `{"type": "plan", "gear": int, "cards": [card ids]}`.
static func validate_plan(state: RaceState, p: int, cmd: Dictionary) -> CmdResult:
	var r := can_plan(state, p)
	if not r.ok:
		return r
	if not (cmd.get("gear") is int or cmd.get("gear") is float) or not cmd.get("cards") is Array:
		return CmdResult.fail(&"bad_args")
	var ps := state.player(p)
	var gear := int(cmd["gear"])
	var reason := PlanRules.gear_reason(ps, gear)
	if reason == &"need_heat":
		return CmdResult.fail(reason, {"amount": PlanRules.shift_cost(ps.gear, gear)})
	if reason != &"":
		return CmdResult.fail(reason, {"gear": gear})
	return PlanRules.check_cards(state, ps, gear, _ids(cmd["cards"]))


static func apply_plan(state: RaceState, p: int, cmd: Dictionary) -> int:
	var ps := state.player(p)
	ps.planned = true
	ps.plan_gear = int(cmd["gear"])
	ps.plan_cards = _ids(cmd["cards"])
	state.emit({"type": "plan_submitted", "p": p})
	for other in state.racing():
		if not other.planned:
			return Flow.STAY
	return Flow.START_RESOLVE


static func validate_unplan(state: RaceState, p: int, _cmd: Dictionary) -> CmdResult:
	if state.phase != RacePhase.PLAN:
		return CmdResult.fail(&"wrong_phase")
	if not state.player(p).planned:
		return CmdResult.fail(&"not_planned")
	return CmdResult.success()


static func apply_unplan(state: RaceState, p: int, _cmd: Dictionary) -> int:
	var ps := state.player(p)
	ps.planned = false
	ps.plan_gear = 0
	ps.plan_cards.clear()
	state.emit({"type": "plan_withdrawn", "p": p})
	return Flow.STAY


## Applies every plan: gears shift (Heat paid for ±2), planned cards go face
## down to the play area. Emits `plans_revealed` then `heat_paid` (cause "shift").
static func reveal_plans(state: RaceState) -> void:
	var gears := {}
	var paying: Array[PlayerState] = []
	for p in state.racing():
		var cost := PlanRules.shift_cost(p.gear, p.plan_gear)
		p.cluttered = PlanRules.is_cluttered(state, p, p.plan_gear)
		gears[p.id] = {"from": p.gear, "to": p.plan_gear, "heat_paid": cost}
		if cost > 0:
			paying.append(p)
		p.gear = p.plan_gear
		for id in p.plan_cards:
			p.hand.erase(id)
			p.play.append(id)
		p.play_revealed = false
		p.planned = false
		p.plan_cards.clear()
	state.emit({
		"type": "plans_revealed", "gears": gears,
		"order": state.turn_order.duplicate(), "adrenaline": state.adrenaline.duplicate(),
	})
	for p in paying:
		Piles.pay_heat(state, p, 1, "shift")


static func _ids(raw: Array) -> Array[String]:
	var out: Array[String] = []
	for v: Variant in raw:
		out.append(str(v))
	return out
