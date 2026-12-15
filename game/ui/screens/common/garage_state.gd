extends RefCounted
## Read helpers over the public Garage draft view (Session.public_snapshot()
## "garage": round, rounds, market, order, picker, drafted, ready).


## The public draft view ({} without a Garage match).
static func view() -> Dictionary:
	var g: Variant = Session.public_snapshot().get("garage")
	return g if g is Dictionary else {}


## Players who already picked in the current round.
static func picked_this_round() -> Array[int]:
	var g := view()
	var out: Array[int] = []
	var drafted: Array = g.get("drafted", [])
	for p in drafted.size():
		if (drafted[p] as Array).size() >= int(g.get("round", 1)):
			out.append(p)
	return out


## Cards drafted so far, all players together.
static func picks_done() -> int:
	var n := 0
	for cards: Variant in view().get("drafted", []):
		n += (cards as Array).size()
	return n


## Who picks now (-1 outside the DRAFT phase).
static func picker() -> int:
	return int(view().get("picker", -1)) if Session.phase() == RacePhase.DRAFT else -1
