extends RefCounted
## Step 8 for a bot: drops dead weight before drawing back to 7 cards.
## Fast section ahead: low Speed cards go. Slow corner within reach: low cards
## are kept (they will be needed). Upgrades go when not worth keeping.

const BotView := preload("res://core/bot/bot_view.gd")
const BotCards := preload("res://core/bot/bot_cards.gd")

## Spaces per gear a car typically covers in one round.
const SPACES_PER_GEAR := 2.5
## A corner is "slow" when its limit is below this many spaces per gear.
const SLOW_LIMIT_PER_GEAR := 2.0


## `discard` command for the DISCARD step (may discard nothing).
static func decide(view: BotView) -> Dictionary:
	var hv := view.heat_value(maxi(0, view.engine_heat() - 1))
	var slow := _slow_corner_ahead(view)
	var picks: Array[String] = []
	for id: Variant in view.options["discardable"]:
		var card := view.hand_card(str(id))
		if card.is_empty():
			continue
		var speeds: Array = card["speeds"]
		if card["kind"] == CardKind.UPGRADE:
			if BotCards.value(card, hv) < 0.0:
				picks.append(str(id))
		elif speeds.size() == 1 and not slow and int(speeds[0]) <= _low_card_threshold(view):
			picks.append(str(id))
	return {"type": "discard", "cards": picks}


## Highest Speed value treated as dead weight on a straight.
static func _low_card_threshold(view: BotView) -> int:
	if view.gear() >= 3:
		return view.profile.discard_below
	return mini(view.profile.discard_below, 1)


## True when next round probably reaches a corner whose limit is low for the gear.
static func _slow_corner_ahead(view: BotView) -> bool:
	var next := view.corners_ahead(view.progress(), 1)
	if next.is_empty():
		return false
	var corner: Dictionary = next[0]
	var reach := (view.gear() + 1) * SPACES_PER_GEAR
	return float(corner["distance"]) <= reach and int(corner["limit"]) < view.gear() * SLOW_LIMIT_PER_GEAR
