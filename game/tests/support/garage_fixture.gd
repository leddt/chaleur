extends RefCounted
## Helpers to stage Garage upgrade turns (tests only), on the core test track
## (core_fixture.gd) with the Garage module on (quick start, piles replaced).

const F := preload("res://tests/support/core_fixture.gd")


## Two cars: car 0 at `at` plays `play` (gear = play.size(), free shift) with
## `hand` left in hand, `deck` as its whole draw deck (top first), an empty
## discard and `heat` Heat in the Engine. Car 1 stays at `other_at` (ahead by
## default, so it moves first and car 0 has Adrenaline: its React step always
## waits for input). Returns `{"e": RaceEngine, "events": [...]}` with the
## events up to car 0's first input (or the end of its turn).
static func turn(
	play: Array, deck: Array = [], heat: int = 6, at: int = 10, hand: Array = [], other_at: int = 22
) -> Dictionary:
	var e := RaceEngine.create(F.garage_config(2, true, false, true), F.track())
	F.place(e, 0, at, 0)
	F.place(e, 1, other_at, 1)
	F.restart_round(e)
	F.set_pile(e, 0, "deck", deck)
	F.set_pile(e, 0, "discard", [])
	F.set_heat(e, 0, heat)
	F.set_pile(e, 0, "hand", play + hand)
	e.state.player(0).gear = play.size()
	var events: Array[Dictionary] = []
	events.append_array(F.plan_stay(e, [1]))
	events.append_array(F.plan(e, 0, play.size(), play).events)
	events.append_array(F.run_until_turn(e, 0))
	return {"e": e, "events": events}


## Id of the first card of `def_id` in player `p`'s pile.
static func id_in(e: RaceEngine, p: int, pile: String, def_id: String) -> String:
	var ps := e.state.player(p)
	var ids: Array[String] = ps.get(pile)
	for id in ids:
		if e.state.def_id_of(id) == def_id:
			return id
	return ""


## Index of the first symbol of `kind` on `card`.
static func symbol_index(e: RaceEngine, card: String, kind: String) -> int:
	var symbols := e.state.def_of(card).symbols
	for i in symbols.size():
		if symbols[i]["kind"] == kind:
			return i
	return -1


## `symbol_used` events of `kind`.
static func used(events: Array[Dictionary], kind: String) -> Array[Dictionary]:
	return F.of_type(events, "symbol_used").filter(func(ev: Dictionary) -> bool: return ev["kind"] == kind)
