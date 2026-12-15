extends RefCounted
## Garage stages of step 3 (rules-garage §5 "Recommended model"): after the
## Stress flips, "+" flips, then the Heat costs (sub-step REVEAL_COSTS: pay,
## cool down, or fall back), then Scrap / Adjust Speed Limit, then the choice of
## multi-speed values (sub-step REVEAL_CHOICE), then the single move.

const UpgradeEffects := preload("res://core/garage/upgrade_effects.gd")
const SymbolBook := preload("res://core/garage/symbol_book.gd")
const SymbolState := preload("res://core/garage/symbol_state.gd")


## Registers the symbols of every revealed card; cards without a Heat cost
## are active at once.
static func register_play(state: RaceState, p: PlayerState) -> void:
	for id in p.play:
		if state.def_of(id).symbols.is_empty():
			continue
		SymbolBook.register(state, id)
		if not SymbolBook.has_cost(state, id):
			UpgradeEffects.activate(state, id)


## "+" symbols of the active cards.
static func resolve_plus(state: RaceState, p: PlayerState) -> void:
	for id in p.play.duplicate():
		UpgradeEffects.resolve_plus(state, p, id)


## Settles what can be settled without input: every cost that cannot be paid,
## even after all possible cooldowns, falls back. Returns true when no cost
## is left (otherwise the player must `pay_cost`, possibly after `cooldown`).
static func settle_costs(state: RaceState, p: PlayerState) -> bool:
	for s in SymbolBook.pending_costs(state):
		if s["state"] == SymbolState.PENDING and not affordable(state, p, int(s["amount"])):
			UpgradeEffects.fall_back(state, p, str(s["card"]))
	return SymbolBook.pending_costs(state).is_empty()


## True if `amount` Heat can be paid now or after the cooldowns still allowed.
static func affordable(state: RaceState, p: PlayerState, amount: int) -> bool:
	var heat_in_hand := p.hand.filter(func(id: String) -> bool: return state.def_of(id).is_heat()).size()
	return p.engine.size() + mini(state.turn.cooldown_left(), heat_in_hand) >= amount


## Scrap and Adjust Speed Limit of the active cards (after "+" and costs).
static func resolve_mandatory(state: RaceState, p: PlayerState) -> void:
	for id in p.play.duplicate():
		UpgradeEffects.resolve_mandatory(state, p, id)


## Multi-speed cards in the play area whose value is not chosen yet.
static func pending_choices(state: RaceState, p: PlayerState) -> Array[String]:
	return p.play.filter(func(id: String) -> bool:
		return state.def_of(id).speeds.size() > 1 and not state.turn.chosen_speeds.has(id))
