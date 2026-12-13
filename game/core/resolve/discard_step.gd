extends RefCounted
## Step 8 — Discard any number of discardable cards (never Heat or Stress).

const TurnGate := preload("res://core/resolve/turn_gate.gd")
const Flow := preload("res://core/resolve/flow_directive.gd")


static func discardable(state: RaceState, p: PlayerState) -> Array[String]:
	return p.hand.filter(func(id: String) -> bool: return state.def_of(id).discardable)


static func skip_reason(state: RaceState) -> String:
	if state.turn.cluttered:
		return "cluttered"
	var p := state.player(state.turn.player)
	if p.finished:
		return "finished"
	if discardable(state, p).is_empty():
		return "nothing_to_discard"
	return ""


static func enter(_state: RaceState) -> bool:
	return false


## `{"type": "discard", "cards": [card ids]}` (may be empty).
static func validate(state: RaceState, p: int, cmd: Dictionary) -> CmdResult:
	var r := TurnGate.check(state, p, RaceStep.DISCARD)
	if not r.ok:
		return r
	if not cmd.get("cards") is Array:
		return CmdResult.fail(&"bad_args")
	var ps := state.player(p)
	var seen := {}
	for v: Variant in cmd["cards"]:
		var id := str(v)
		if seen.has(id):
			return CmdResult.fail(&"duplicate_card", {"card": id})
		seen[id] = true
		if not id in ps.hand:
			return CmdResult.fail(&"card_not_in_hand", {"card": id})
		if not state.def_of(id).discardable:
			return CmdResult.fail(&"not_discardable", {"card": id})
	return CmdResult.success()


static func apply(state: RaceState, p: int, cmd: Dictionary) -> int:
	var ps := state.player(p)
	var ids: Array[String] = []
	for v: Variant in cmd["cards"]:
		ids.append(str(v))
	for id in ids:
		ps.hand.erase(id)
		ps.discard.append(id)
	state.emit({"type": "discard", "p": p, "cards": state.cards(ids), "cause": "discard"})
	return Flow.FINISH_STEP
