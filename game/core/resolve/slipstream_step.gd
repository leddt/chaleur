extends RefCounted
## Step 6 — Slipstream: +2 spaces (+ Garage bonus) when next to or one space
## behind a car on the board. Never increases Speed.

const Movement := preload("res://core/resolve/movement.gd")
const TurnGate := preload("res://core/resolve/turn_gate.gd")
const Flow := preload("res://core/resolve/flow_directive.gd")
const UpgradeEffects := preload("res://core/garage/upgrade_effects.gd")
const SymbolBook := preload("res://core/garage/symbol_book.gd")
const SymbolState := preload("res://core/garage/symbol_state.gd")

const BASE_DISTANCE := 2


## Slipstream boost (advanced rules: the 2 Spaces "may be increased by #").
## Each Slipstream symbol in play is optional on its own, so the player picks
## any subset of them; a subset that would reach the finish line is refused
## (the plain 2 spaces decide whether slipstreaming is allowed at all).


## Spaces moved for a slipstream with `boost` extra spaces (see boost_choices).
static func distance(state: RaceState, boost: int = -1) -> int:
	return BASE_DISTANCE + (max_boost(state) if boost < 0 else boost)


## Ready Slipstream symbols of the active car.
static func boost_symbols(state: RaceState) -> Array[Dictionary]:
	if state.turn == null:
		return []
	return SymbolBook.find(state, SymbolKind.SLIPSTREAM, SymbolState.READY)


## Extra-space totals the player can choose (ascending, 0 excluded): every
## sum of a subset of the ready symbols that stays before the finish line.
static func boost_choices(state: RaceState) -> Array[int]:
	var out: Array[int] = []
	var syms := boost_symbols(state)
	if syms.is_empty():
		return out
	var p := state.player(state.turn.player)
	var finish := state.track.finish_progress()
	for mask in range(1, 1 << syms.size()):
		var total := _sum(syms, mask)
		if p.progress + BASE_DISTANCE + total < finish and not total in out:
			out.append(total)
	out.sort()
	return out


## Largest available boost (0 when none).
static func max_boost(state: RaceState) -> int:
	var c := boost_choices(state)
	return c[-1] if not c.is_empty() else 0


## Symbols to use for a boost of exactly `total` (fewest symbols first).
static func symbols_for(state: RaceState, total: int) -> Array[Dictionary]:
	var syms := boost_symbols(state)
	var best: Array[Dictionary] = []
	var best_count := 999
	for mask in range(1, 1 << syms.size()):
		if _sum(syms, mask) != total:
			continue
		var pick: Array[Dictionary] = []
		for i in syms.size():
			if mask & (1 << i):
				pick.append(syms[i])
		if pick.size() < best_count:
			best = pick
			best_count = pick.size()
	return best


static func _sum(syms: Array[Dictionary], mask: int) -> int:
	var total := 0
	for i in syms.size():
		if mask & (1 << i):
			total += int(syms[i]["amount"])
	return total


## Requested boost of a command: absent/false = none (plain 2 spaces), int =
## exact extra spaces, true = explicitly every symbol (largest boost). Each
## boost symbol is optional, so nothing is boosted unless asked for.
static func requested_boost(state: RaceState, cmd: Dictionary) -> int:
	var b: Variant = cmd.get("boost", false)
	if b is bool:
		return max_boost(state) if b else 0
	return int(b)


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


## `{"type": "slipstream", "use": bool, "boost"?: bool | int}` — `boost`:
## absent/false = plain 2, int = one of boost_choices (exact extra spaces),
## true = largest available boost.
static func validate(state: RaceState, p: int, cmd: Dictionary) -> CmdResult:
	var r := TurnGate.check(state, p, RaceStep.SLIPSTREAM)
	if not r.ok:
		return r
	if not cmd.get("use") is bool:
		return CmdResult.fail(&"bad_args")
	var b: Variant = cmd.get("boost", false)
	if not (b is bool or b is int or (b is float and float(b) == floorf(float(b)))):
		return CmdResult.fail(&"bad_args")
	if not b is bool and bool(cmd["use"]):
		var n := int(b)
		if n != 0 and not n in boost_choices(state):
			return CmdResult.fail(&"bad_args")
	return CmdResult.success()


static func apply(state: RaceState, p: int, cmd: Dictionary) -> int:
	var ps := state.player(p)
	var use := bool(cmd["use"])
	var boost := requested_boost(state, cmd) if use else 0
	var spaces := distance(state, boost)
	state.turn.slipstream_used = use
	state.emit({"type": "slipstream", "p": p, "used": use, "distance": spaces if use else 0})
	if use:
		ps.add_stat("slipstreams")
		if boost > 0:
			UpgradeEffects.note_slipstream(state, ps, symbols_for(state, boost))
		Movement.advance(state, ps, spaces, "slipstream")
	return Flow.FINISH_STEP
