extends RefCounted
## `direct_play` (React): an upgrade with the Direct Play symbol is played from
## the hand and applies as if revealed in step 3 (advanced rules p. 4). Its
## Heat cost is settled before it moves the car. A cost the Engine cannot pay
## yet but could after cooldowns is refused (`need_heat`: cool down first, the
## fallback is only for a cost that cannot be paid at all). An unpayable cost
## discards the card and plays a random basic card instead (fallback flip).

const TurnGate := preload("res://core/resolve/turn_gate.gd")
const Flow := preload("res://core/resolve/flow_directive.gd")
const Movement := preload("res://core/resolve/movement.gd")
const Speed := preload("res://core/resolve/speed.gd")
const UpgradeEffects := preload("res://core/garage/upgrade_effects.gd")
const SymbolBook := preload("res://core/garage/symbol_book.gd")
const RevealGarage := preload("res://core/garage/reveal_garage.gd")


## Direct Play cards in `p`'s hand.
static func cards_in_hand(state: RaceState, p: PlayerState) -> Array[String]:
	return p.hand.filter(func(id: String) -> bool: return state.def_of(id).has_symbol(SymbolKind.DIRECT_PLAY))


## Heat cost printed on a card (0 if none).
static func cost_of(state: RaceState, card_id: String) -> int:
	var total := 0
	for s in state.def_of(card_id).symbols:
		if s["kind"] == SymbolKind.HEAT:
			total += int(s["amount"])
	return total


## `{"type": "direct_play", "card": String, "speed": int (multi-speed cards only)}`.
static func validate(state: RaceState, p: int, cmd: Dictionary) -> CmdResult:
	var r := TurnGate.check(state, p, RaceStep.REACT)
	if not r.ok:
		return r
	var card := str(cmd.get("card", ""))
	if not card in state.player(p).hand:
		return CmdResult.fail(&"card_not_in_hand", {"card": card})
	if not state.def_of(card).has_symbol(SymbolKind.DIRECT_PLAY):
		return CmdResult.fail(&"not_direct_play", {"card": card})
	var speeds := Array(state.def_of(card).speeds)
	var speed := int(cmd.get("speed", -1))
	if speeds.size() > 1 and not speed in speeds:
		return CmdResult.fail(&"invalid_speed", {"speed": speed, "speeds": speeds})
	var cost := cost_of(state, card)
	var ps := state.player(p)
	if ps.engine.size() < cost and RevealGarage.affordable(state, ps, cost):
		return CmdResult.fail(&"need_heat", {"amount": cost})
	return CmdResult.success()


static func apply(state: RaceState, p: int, cmd: Dictionary) -> int:
	var ps := state.player(p)
	var card := str(cmd["card"])
	ps.hand.erase(card)
	ps.play.append(card)
	if state.def_of(card).speeds.size() > 1:
		state.turn.chosen_speeds[card] = int(cmd["speed"])
	SymbolBook.register(state, card)
	state.emit({"type": "direct_play", "p": p, "card": state.card(card)})
	var start := state.turn.speed_parts.size()
	if not _settle_cost(state, ps, card):
		_add_part(state, UpgradeEffects.fall_back(state, ps, card))
	else:
		UpgradeEffects.use(state, ps, _direct_play_entry(state, card))
		UpgradeEffects.activate(state, card)
		for id in UpgradeEffects.resolve_plus(state, ps, card):
			_add_part(state, id)
		UpgradeEffects.resolve_mandatory(state, ps, card)
		_add_part(state, card)
	var gained := 0
	for i in range(start, state.turn.speed_parts.size()):
		gained += int(state.turn.speed_parts[i]["value"])
	Speed.emit_total(state, ps)
	Movement.advance(state, ps, gained, "direct_play")
	return Flow.STAY


## Pays every Heat cost of `card` if the Engine holds enough; false otherwise
## (validate already refused a cost that cooldowns could still cover).
static func _settle_cost(state: RaceState, p: PlayerState, card: String) -> bool:
	if p.engine.size() < cost_of(state, card):
		return false
	for s in SymbolBook.pending_costs(state):
		if s["card"] == card:
			UpgradeEffects.pay_cost(state, p, s)
	return true


static func _direct_play_entry(state: RaceState, card: String) -> Dictionary:
	for s in SymbolBook.of_card(state, card):
		if s["kind"] == SymbolKind.DIRECT_PLAY:
			return s
	return {}


static func _add_part(state: RaceState, card: String) -> void:
	if card.is_empty():
		return
	var value := Speed.card_value(state, card)
	if value >= 0:
		state.turn.speed_parts.append({"source": card, "value": value})
