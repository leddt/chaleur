extends RefCounted
## Common preconditions for commands issued during a turn.


## Fails unless it is `p`'s turn and the race waits on step `step` (or on one
## of `steps`, when given).
static func check(state: RaceState, p: int, step: String, steps: Array[String] = []) -> CmdResult:
	if state.phase != RacePhase.RESOLVE:
		return CmdResult.fail(&"wrong_phase")
	if state.active() != p:
		return CmdResult.fail(&"not_your_turn")
	var current := state.sub_step if not state.sub_step.is_empty() else state.step
	var allowed: Array[String] = steps.duplicate()
	if allowed.is_empty():
		allowed.append(step)
	if not state.awaiting or not current in allowed:
		return CmdResult.fail(&"wrong_step")
	return CmdResult.success()
