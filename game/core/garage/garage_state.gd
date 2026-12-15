class_name GarageState
extends RefCounted
## Garage module draft state (advanced rules p. 3): 3 rounds of picks from a
## face-up market of `players + 3` cards, then a review before the race.
## Card ids are race card instances (`"g_cNN"`) registered in RaceState.

const ROUNDS := 3
## Extra market cards on top of one per player.
const MARKET_EXTRA := 3

## Current draft round, 1..ROUNDS (ROUNDS once the draft is done).
var round_number: int = 0
## Remaining garage deck, top first (secret order).
var deck: Array[String] = []
## Face-up market of the current round (picked cards leave it).
var market: Array[String] = []
## Pick order of the current round (players).
var order: Array[int] = []
## Index in `order` of the player who picks next.
var pick_index: int = 0
## Upgrades taken by each player (index = player id), in pick order.
var drafted: Array = []
## Leftover market cards, out of the game.
var discard: Array[String] = []
## Players who confirmed their car in GARAGE_REVIEW.
var ready: Array[int] = []
## Upgrades were dealt at random (no draft, no review).
var quick_start: bool = false


## Player whose pick it is, or -1 when nobody picks.
func picker() -> int:
	if pick_index < 0 or pick_index >= order.size():
		return -1
	return order[pick_index]


func drafted_by(p: int) -> Array[String]:
	var out: Array[String] = []
	out.assign(drafted[p])
	return out


func to_dict() -> Dictionary:
	return {
		"round": round_number, "deck": deck.duplicate(), "market": market.duplicate(),
		"order": order.duplicate(), "pick_index": pick_index, "drafted": drafted.duplicate(true),
		"discard": discard.duplicate(), "ready": ready.duplicate(), "quick_start": quick_start,
	}


static func from_dict(d: Dictionary) -> GarageState:
	var g := GarageState.new()
	g.round_number = int(d.get("round", 0))
	g.deck.assign(d.get("deck", []))
	g.market.assign(d.get("market", []))
	for v: Variant in d.get("order", []):
		g.order.append(int(v))
	g.pick_index = int(d.get("pick_index", 0))
	for picks: Variant in d.get("drafted", []):
		var ids: Array[String] = []
		ids.assign(picks)
		g.drafted.append(ids)
	g.discard.assign(d.get("discard", []))
	for v: Variant in d.get("ready", []):
		g.ready.append(int(v))
	g.quick_start = bool(d.get("quick_start", false))
	return g
