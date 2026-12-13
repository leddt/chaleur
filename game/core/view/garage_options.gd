extends RefCounted
## The `"garage"` part of `RaceEngine.options(player)` (shape in core/README.md).

const Commands := preload("res://core/commands.gd")
const TurnGate := preload("res://core/resolve/turn_gate.gd")
const GarageCmds := preload("res://core/garage/garage_cmds.gd")
const DirectPlay := preload("res://core/garage/direct_play.gd")
const RevealGarage := preload("res://core/garage/reveal_garage.gd")
const SymbolBook := preload("res://core/garage/symbol_book.gd")


## Null when the Garage module is off.
static func build(state: RaceState, p: int) -> Variant:
	if state.garage == null:
		return null
	var d := {"draft": draft_view(state)}
	if state.active() == p:
		d.merge(_turn(state, p))
	return d


## Public draft state (also used by snapshots).
static func draft_view(state: RaceState) -> Dictionary:
	var g := state.garage
	var drafted: Array = []
	for pl in state.players:
		drafted.append(state.cards(g.drafted_by(pl.id)))
	return {
		"round": g.round_number, "rounds": GarageState.ROUNDS, "market": state.cards(g.market),
		"order": g.order.duplicate(), "picker": g.picker(), "drafted": drafted,
		"ready": g.ready.duplicate(), "quick_start": g.quick_start, "deck_count": g.deck.size(),
	}


static func _turn(state: RaceState, p: int) -> Dictionary:
	var ps := state.player(p)
	var symbols: Array[Dictionary] = []
	var accelerate: Array[Dictionary] = []
	for s in state.turn.symbols:
		var view := {
			"card": s["card"], "symbol": s["symbol"], "kind": s["kind"], "amount": s["amount"],
			"state": s["state"], "on": s["on"],
		}
		var cmd := {"card": s["card"], "symbol": s["symbol"]}
		if s["kind"] == SymbolKind.ACCELERATE:
			cmd.merge({"type": "set_accelerate", "on": true})
			accelerate.append(view.merged(Commands.validate(state, p, cmd).to_option()))
		else:
			symbols.append(view.merged(_use_option(state, p, s)))
	return {
		"symbols": symbols, "accelerate": accelerate,
		"accelerate_bonus": SymbolBook.used_count(state),
		"costs": _costs(state, ps), "choices": _choices(state, ps),
		"direct_play": _direct_play(state, ps),
	}


## `use_symbol` availability: gate (turn / step) first, then the symbol itself.
static func _use_option(state: RaceState, p: int, s: Dictionary) -> Dictionary:
	var gate := TurnGate.check(state, p, RaceStep.REACT)
	if not gate.ok:
		return gate.to_option()
	return GarageCmds.symbol_reason(state, s).to_option()


static func _costs(state: RaceState, ps: PlayerState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in SymbolBook.pending_costs(state):
		var cmd := {"type": "pay_cost", "card": s["card"], "symbol": s["symbol"]}
		out.append(Commands.validate(state, ps.id, cmd).to_option({
			"card": s["card"], "symbol": s["symbol"], "amount": s["amount"],
			"affordable": RevealGarage.affordable(state, ps, int(s["amount"])),
		}))
	return out


static func _choices(state: RaceState, ps: PlayerState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in RevealGarage.pending_choices(state, ps):
		out.append({"card": id, "speeds": Array(state.def_of(id).speeds)})
	return out


static func _direct_play(state: RaceState, ps: PlayerState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in DirectPlay.cards_in_hand(state, ps):
		var speeds := Array(state.def_of(id).speeds)
		var cmd := {"type": "direct_play", "card": id, "speed": speeds[0] if not speeds.is_empty() else -1}
		var cost := DirectPlay.cost_of(state, id)
		out.append(Commands.validate(state, ps.id, cmd).to_option({
			"card": id, "speeds": speeds, "cost": cost, "cost_payable": ps.engine.size() >= cost,
		}))
	return out
