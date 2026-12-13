extends RefCounted
## Command dispatch: validation (no mutation) and application per command type.
## Handlers return a FlowDirective telling the router how the turn proceeds.

const PlanCmds := preload("res://core/plan/plan_cmds.gd")
const ReactCmds := preload("res://core/resolve/react_cmds.gd")
const SlipstreamStep := preload("res://core/resolve/slipstream_step.gd")
const DiscardStep := preload("res://core/resolve/discard_step.gd")
const TurnFlow := preload("res://core/resolve/turn_flow.gd")
const Flow := preload("res://core/resolve/flow_directive.gd")
const Draft := preload("res://core/garage/draft.gd")
const GarageCmds := preload("res://core/garage/garage_cmds.gd")
const DirectPlay := preload("res://core/garage/direct_play.gd")

## Command types handled by the engine (core game + Garage module).
const TYPES: Array[String] = [
	"plan", "unplan", "cooldown", "boost", "adrenaline", "end_react", "slipstream", "discard",
	"draft_pick", "garage_ready", "pay_cost", "choose_speed", "use_symbol", "direct_play",
	"set_accelerate",
]


static func validate(state: RaceState, p: int, cmd: Dictionary) -> CmdResult:
	if state.phase == RacePhase.FINISHED:
		return CmdResult.fail(&"race_finished")
	match str(cmd.get("type", "")):
		"plan":
			return PlanCmds.validate_plan(state, p, cmd)
		"unplan":
			return PlanCmds.validate_unplan(state, p, cmd)
		"cooldown":
			return ReactCmds.validate_cooldown(state, p, cmd)
		"boost":
			return ReactCmds.validate_boost(state, p, cmd)
		"adrenaline":
			return ReactCmds.validate_adrenaline(state, p, cmd)
		"end_react":
			return ReactCmds.validate_end_react(state, p, cmd)
		"slipstream":
			return SlipstreamStep.validate(state, p, cmd)
		"discard":
			return DiscardStep.validate(state, p, cmd)
		"draft_pick":
			return Draft.validate_pick(state, p, cmd)
		"garage_ready":
			return Draft.validate_ready(state, p, cmd)
		"pay_cost":
			return GarageCmds.validate_pay_cost(state, p, cmd)
		"choose_speed":
			return GarageCmds.validate_choose_speed(state, p, cmd)
		"use_symbol":
			return GarageCmds.validate_use_symbol(state, p, cmd)
		"direct_play":
			return DirectPlay.validate(state, p, cmd)
		"set_accelerate":
			return GarageCmds.validate_set_accelerate(state, p, cmd)
	return CmdResult.fail(&"unknown_command", {"type": str(cmd.get("type", ""))})


## Applies an already validated command, then lets the turn flow advance.
static func apply(state: RaceState, p: int, cmd: Dictionary) -> void:
	var directive := Flow.STAY
	match str(cmd["type"]):
		"plan":
			directive = PlanCmds.apply_plan(state, p, cmd)
		"unplan":
			directive = PlanCmds.apply_unplan(state, p, cmd)
		"cooldown":
			directive = ReactCmds.apply_cooldown(state, p, cmd)
		"boost":
			directive = ReactCmds.apply_boost(state, p, cmd)
		"adrenaline":
			directive = ReactCmds.apply_adrenaline(state, p, cmd)
		"end_react":
			directive = ReactCmds.apply_end_react(state, p, cmd)
		"slipstream":
			directive = SlipstreamStep.apply(state, p, cmd)
		"discard":
			directive = DiscardStep.apply(state, p, cmd)
		"draft_pick":
			directive = Draft.apply_pick(state, p, cmd)
		"garage_ready":
			directive = Draft.apply_ready(state, p, cmd)
		"pay_cost":
			directive = GarageCmds.apply_pay_cost(state, p, cmd)
		"choose_speed":
			directive = GarageCmds.apply_choose_speed(state, p, cmd)
		"use_symbol":
			directive = GarageCmds.apply_use_symbol(state, p, cmd)
		"direct_play":
			directive = DirectPlay.apply(state, p, cmd)
		"set_accelerate":
			directive = GarageCmds.apply_set_accelerate(state, p, cmd)
	match directive:
		Flow.FINISH_STEP:
			TurnFlow.finish_step(state)
		Flow.CONTINUE_STEP:
			TurnFlow.continue_step(state)
		Flow.START_RESOLVE:
			PlanCmds.reveal_plans(state)
			TurnFlow.start_resolve(state)
