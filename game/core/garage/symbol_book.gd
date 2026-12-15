extends RefCounted
## Queries on the upgrade symbol entries of the turn (`TurnState.symbols`).

const SymbolState := preload("res://core/garage/symbol_state.gd")


## Adds one entry per printed symbol of `card_id`. A card with a Heat cost
## starts with its Heat symbols PENDING and everything else LOCKED; other cards
## start LOCKED too and are activated by the caller.
static func register(state: RaceState, card_id: String) -> void:
	var def := state.def_of(card_id)
	for i in def.symbols.size():
		var s: Dictionary = def.symbols[i]
		var kind := str(s["kind"])
		state.turn.symbols.append({
			"card": card_id, "symbol": i, "kind": kind, "amount": int(s["amount"]),
			"state": SymbolState.PENDING if kind == SymbolKind.HEAT else SymbolState.LOCKED,
			"on": false,
		})


## True when the card prints a Heat cost.
static func has_cost(state: RaceState, card_id: String) -> bool:
	return state.def_of(card_id).has_symbol(SymbolKind.HEAT)


## The entry of symbol `index` of `card_id`, or {} if none.
static func entry(state: RaceState, card_id: String, index: int) -> Dictionary:
	for s in state.turn.symbols:
		if s["card"] == card_id and int(s["symbol"]) == index:
			return s
	return {}


static func of_card(state: RaceState, card_id: String) -> Array[Dictionary]:
	return state.turn.symbols.filter(func(s: Dictionary) -> bool: return s["card"] == card_id)


## Entries of `kind` (any kind when ""), optionally restricted to `in_state`.
static func find(state: RaceState, kind: String, in_state: String = "") -> Array[Dictionary]:
	return state.turn.symbols.filter(func(s: Dictionary) -> bool:
		return (kind.is_empty() or s["kind"] == kind) and (in_state.is_empty() or s["state"] == in_state))


## Heat cost entries still to settle.
static func pending_costs(state: RaceState) -> Array[Dictionary]:
	return find(state, SymbolKind.HEAT, SymbolState.PENDING)


## Kinds of `TurnState.symbols_used` entries that are "+" symbols: the "+"
## printed on upgrades, Stress cards and Boost all reveal an extra card.
const PLUS_KINDS: Array[String] = [SymbolKind.PLUS, CardKind.STRESS, "boost"]


## Number of "+" symbols used so far this turn: what one Accelerate icon adds
## (advanced rules: +1 Speed for every "+" symbol used, from Upgrades, Stress,
## Boost…; it applies to all of them).
static func used_count(state: RaceState) -> int:
	return state.turn.symbols_used.filter(func(u: Dictionary) -> bool:
		return str(u["kind"]) in PLUS_KINDS).size()
