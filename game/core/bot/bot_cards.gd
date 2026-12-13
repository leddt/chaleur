extends RefCounted
## Rough worth of a card for a bot (draft picks, Salvage, discards), in
## spaces. Works on card wire dictionaries (`CardDb.face` + `id`).

## Average basic Speed card: cards above it speed the car up.
const AVERAGE_SPEED := 2.5
const SPEED_WEIGHT := 0.6
const FLEX_WEIGHT := 0.7
## Worth per symbol unit (Heat costs use the profile's Heat value instead).
const SYMBOL_WORTH := {
	SymbolKind.PLUS: 2.2,
	SymbolKind.COOLDOWN: 1.0,
	SymbolKind.ADJUST_LIMIT: 1.0,
	SymbolKind.REDUCE_STRESS: 0.6,
	SymbolKind.SLIPSTREAM: 0.5,
	SymbolKind.REFRESH: 0.4,
	SymbolKind.SALVAGE: 0.3,
	SymbolKind.SCRAP: 0.05,
	SymbolKind.DIRECT_PLAY: 0.8,
	SymbolKind.ACCELERATE: 0.8,
}
## Dead cards: they only clutter the hand.
const HEAT_CARD_WORTH := -1.0
const STRESS_CARD_WORTH := -1.5


## Worth of `card` for a bot valuing one Heat at `heat_value` spaces.
static func value(card: Dictionary, heat_value: float) -> float:
	match str(card["kind"]):
		CardKind.HEAT:
			return HEAT_CARD_WORTH
		CardKind.STRESS:
			return STRESS_CARD_WORTH
	var speeds: Array = card["speeds"]
	var worth := 0.0
	if not speeds.is_empty():
		worth += (float(speeds.max()) - AVERAGE_SPEED) * SPEED_WEIGHT
		worth += (speeds.size() - 1) * FLEX_WEIGHT
	for s: Dictionary in card["symbols"]:
		if s["kind"] == SymbolKind.HEAT:
			worth -= heat_value * int(s["amount"])
		else:
			worth += float(SYMBOL_WORTH.get(s["kind"], 0.0)) * int(s["amount"])
	return worth


## Ids of the (at most `count`) cards of `cards` worth more than an average
## Speed card, best first.
static func best_cards(cards: Array, count: int, heat_value: float) -> Array[String]:
	var ranked := cards.filter(func(c: Dictionary) -> bool: return value(c, heat_value) > 0.0)
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return value(a, heat_value) > value(b, heat_value))
	var out: Array[String] = []
	for c: Dictionary in ranked.slice(0, count):
		out.append(str(c["id"]))
	return out


## Id of the market card worth the most (first one on ties).
static func best_pick(market: Array, heat_value: float) -> String:
	var best := ""
	var best_worth := -INF
	for c: Dictionary in market:
		var worth := value(c, heat_value)
		if worth > best_worth:
			best_worth = worth
			best = str(c["id"])
	return best


## Sum of the amounts of `kind` symbols printed on `card`.
static func symbol_total(card: Dictionary, kind: String) -> int:
	var total := 0
	for s: Dictionary in card["symbols"]:
		if s["kind"] == kind:
			total += int(s["amount"])
	return total
