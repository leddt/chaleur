extends RefCounted
## Garage turn commands: `pay_cost`, `choose_speed` (REVEAL sub-steps),
## `use_symbol`, `set_accelerate` (REACT).

const Piles := preload("res://core/state/piles.gd")
const TurnGate := preload("res://core/resolve/turn_gate.gd")
const Flow := preload("res://core/resolve/flow_directive.gd")
const RevealStep := preload("res://core/resolve/reveal_step.gd")
const RevealGarage := preload("res://core/garage/reveal_garage.gd")
const UpgradeEffects := preload("res://core/garage/upgrade_effects.gd")
const SymbolBook := preload("res://core/garage/symbol_book.gd")
const SymbolState := preload("res://core/garage/symbol_state.gd")

## Symbols triggered with `use_symbol` (the others apply on their own).
const USABLE: Array[String] = [SymbolKind.SALVAGE, SymbolKind.REDUCE_STRESS, SymbolKind.REFRESH]


## `{"type": "pay_cost", "card": String, "symbol": int}`.
static func validate_pay_cost(state: RaceState, p: int, cmd: Dictionary) -> CmdResult:
	var r := TurnGate.check(state, p, RaceStep.REVEAL_COSTS)
	if not r.ok:
		return r
	r = _entry_check(state, cmd)
	if not r.ok:
		return r
	var s := _entry(state, cmd)
	if s["kind"] != SymbolKind.HEAT or s["state"] != SymbolState.PENDING:
		return CmdResult.fail(&"symbol_unavailable")
	if state.player(p).engine.size() < int(s["amount"]):
		return CmdResult.fail(&"need_heat", {"amount": int(s["amount"])})
	return CmdResult.success()


static func apply_pay_cost(state: RaceState, p: int, cmd: Dictionary) -> int:
	var ps := state.player(p)
	var card := str(cmd["card"])
	UpgradeEffects.pay_cost(state, ps, _entry(state, cmd))
	UpgradeEffects.resolve_plus(state, ps, card)
	if not RevealGarage.settle_costs(state, ps):
		return Flow.STAY
	RevealStep.finish_sub_step(state)
	return Flow.CONTINUE_STEP


## `{"type": "choose_speed", "card": String, "speed": int}`.
static func validate_choose_speed(state: RaceState, p: int, cmd: Dictionary) -> CmdResult:
	var r := TurnGate.check(state, p, RaceStep.REVEAL_CHOICE)
	if not r.ok:
		return r
	if not (cmd.get("speed") is int or cmd.get("speed") is float):
		return CmdResult.fail(&"bad_args")
	var card := str(cmd.get("card", ""))
	var speed := int(cmd["speed"])
	if not card in RevealGarage.pending_choices(state, state.player(p)):
		return CmdResult.fail(&"invalid_speed", {"speed": speed, "speeds": []})
	var speeds := Array(state.def_of(card).speeds)
	if not speed in speeds:
		return CmdResult.fail(&"invalid_speed", {"speed": speed, "speeds": speeds})
	return CmdResult.success()


static func apply_choose_speed(state: RaceState, p: int, cmd: Dictionary) -> int:
	var card := str(cmd["card"])
	state.turn.chosen_speeds[card] = int(cmd["speed"])
	state.emit({"type": "speed_chosen", "p": p, "card": card, "speed": int(cmd["speed"])})
	if not RevealGarage.pending_choices(state, state.player(p)).is_empty():
		return Flow.STAY
	RevealStep.finish_sub_step(state)
	return Flow.CONTINUE_STEP


## `{"type": "use_symbol", "card": String, "symbol": int, "args": {...}}`:
## Salvage `{"cards": [discard ids]}` (0..amount), Reduce Stress
## `{"cards": [Stress ids in hand]}` (0..amount), Refresh `{"on": bool}`.
static func validate_use_symbol(state: RaceState, p: int, cmd: Dictionary) -> CmdResult:
	var r := TurnGate.check(state, p, RaceStep.REACT)
	if not r.ok:
		return r
	r = _entry_check(state, cmd)
	if not r.ok:
		return r
	var s := _entry(state, cmd)
	r = symbol_reason(state, s)
	if not r.ok:
		return r
	var args: Variant = cmd.get("args", {})
	if not args is Dictionary:
		return CmdResult.fail(&"bad_args")
	if s["kind"] == SymbolKind.REFRESH:
		return CmdResult.success() if (args as Dictionary).get("on") is bool else CmdResult.fail(&"bad_args")
	return _check_picks(state, state.player(p), s, args)


static func apply_use_symbol(state: RaceState, p: int, cmd: Dictionary) -> int:
	var ps := state.player(p)
	var s := _entry(state, cmd)
	var args: Dictionary = cmd.get("args", {})
	match str(s["kind"]):
		SymbolKind.REFRESH:
			s["on"] = bool(args["on"])
			state.emit({"type": "refresh_toggled", "p": p, "card": s["card"], "symbol": s["symbol"], "on": s["on"]})
		SymbolKind.SALVAGE:
			var ids := _ids(args.get("cards", []))
			for id in ids:
				ps.discard.erase(id)
				ps.deck.append(id)
			Piles.shuffle(state, ps.deck)
			UpgradeEffects.use(state, ps, s, {"cards": state.cards(ids)})
		SymbolKind.REDUCE_STRESS:
			var ids := _ids(args.get("cards", []))
			for id in ids:
				ps.hand.erase(id)
				ps.discard.append(id)
			UpgradeEffects.use(state, ps, s, {"cards": state.cards(ids)})
	return Flow.STAY


## `{"type": "set_accelerate", "card": String, "symbol": int, "on": bool}`:
## applied when React ends.
static func validate_set_accelerate(state: RaceState, p: int, cmd: Dictionary) -> CmdResult:
	var r := TurnGate.check(state, p, RaceStep.REACT)
	if not r.ok:
		return r
	r = _entry_check(state, cmd)
	if not r.ok:
		return r
	if not cmd.get("on") is bool:
		return CmdResult.fail(&"bad_args")
	var s := _entry(state, cmd)
	if s["kind"] != SymbolKind.ACCELERATE:
		return CmdResult.fail(&"symbol_unavailable")
	return state_reason(s)


static func apply_set_accelerate(state: RaceState, p: int, cmd: Dictionary) -> int:
	var s := _entry(state, cmd)
	s["on"] = bool(cmd["on"])
	state.emit({"type": "accelerate_set", "p": p, "card": s["card"], "symbol": s["symbol"], "on": s["on"]})
	return Flow.STAY


## Whether `use_symbol` applies to entry `s` right now (ignoring args).
static func symbol_reason(state: RaceState, s: Dictionary) -> CmdResult:
	var r := state_reason(s)
	if not r.ok:
		return r
	if not s["kind"] in USABLE:
		# Applies by itself ("+", Scrap, ASL, Slipstream, Cooldown via `cooldown`…).
		return CmdResult.fail(&"symbol_unavailable")
	var p := state.player(state.turn.player)
	if s["kind"] == SymbolKind.REDUCE_STRESS and _stress_in_hand(state, p).is_empty():
		return CmdResult.fail(&"no_stress_in_hand")
	if s["kind"] == SymbolKind.SALVAGE and p.discard.is_empty():
		return CmdResult.fail(&"discard_empty")
	return CmdResult.success()


## Lifecycle part of a symbol's availability.
static func state_reason(s: Dictionary) -> CmdResult:
	match str(s["state"]):
		SymbolState.USED:
			return CmdResult.fail(&"symbol_used")
		SymbolState.LOCKED, SymbolState.PENDING:
			return CmdResult.fail(&"cost_unpaid")
		SymbolState.VOID:
			return CmdResult.fail(&"symbol_unavailable")
	return CmdResult.success()


static func _check_picks(state: RaceState, p: PlayerState, s: Dictionary, args: Dictionary) -> CmdResult:
	if not args.get("cards", []) is Array:
		return CmdResult.fail(&"bad_args")
	var ids := _ids(args.get("cards", []))
	if ids.size() > int(s["amount"]):
		return CmdResult.fail(&"too_many_cards", {"max": int(s["amount"])})
	var seen := {}
	for id in ids:
		if seen.has(id):
			return CmdResult.fail(&"duplicate_card", {"card": id})
		seen[id] = true
		if s["kind"] == SymbolKind.SALVAGE and not id in p.discard:
			return CmdResult.fail(&"not_in_discard", {"card": id})
		if s["kind"] == SymbolKind.REDUCE_STRESS and not id in _stress_in_hand(state, p):
			return CmdResult.fail(&"not_stress_card", {"card": id})
	return CmdResult.success()


## Card and symbol index of `cmd` designate an upgrade symbol of the turn.
static func _entry_check(state: RaceState, cmd: Dictionary) -> CmdResult:
	if not (cmd.get("symbol") is int or cmd.get("symbol") is float):
		return CmdResult.fail(&"bad_args")
	var card := str(cmd.get("card", ""))
	if not card in state.player(state.turn.player).play:
		return CmdResult.fail(&"symbol_unavailable", {"card": card})
	if _entry(state, cmd).is_empty():
		return CmdResult.fail(&"symbol_unavailable", {"card": card})
	return CmdResult.success()


static func _entry(state: RaceState, cmd: Dictionary) -> Dictionary:
	return SymbolBook.entry(state, str(cmd.get("card", "")), int(cmd.get("symbol", -1)))


static func _stress_in_hand(state: RaceState, p: PlayerState) -> Array[String]:
	return p.hand.filter(func(id: String) -> bool: return state.def_of(id).is_stress())


static func _ids(raw: Array) -> Array[String]:
	var out: Array[String] = []
	for v: Variant in raw:
		out.append(str(v))
	return out
