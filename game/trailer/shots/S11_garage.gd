extends "res://trailer/trailer_shot.gd"
## S11 (bars 23-24, 8 beats): « Garage : gonfle ton char. » Garage draft,
## round 2, Léa to pick (scenario garage_draft). The whole screen with a
## very slow push-in (1.0 → 1.03, nothing cut by an edge): b1-b3 the pointer
## glides over the upgrades (hover lift), b4 she selects « Régime moteur 3 »,
## b6 « Prendre cette carte » is clicked and b6-b7 the card flies to her row
## in « Écuries »; the shot ends as it lands, before the market clears.
## 1 s handle before b1: shot b1 = footage 1.0 s.

const Lens := preload("res://trailer/shots/_strategy_lens.gd")
const HANDLE := 1.0
const BEAT := 60.0 / 144.0

var lens: Node
var _pick := ""


func _init() -> void:
	bpm = 144.0
	duration = HANDLE + 8.0 * BEAT + HANDLE + 0.4


func b(n: float) -> float:
	return HANDLE + (n - 1.0) * BEAT


func garage() -> GarageScreen:
	return screen() as GarageScreen


func setup() -> void:
	await open_scenario("garage_draft")
	await wait_until(func() -> bool:
		return garage() != null and garage().draft.market.selectable and not garage().draft.market.free_ids().is_empty(), 10.0)
	_pick = _find_card("rpm", 3)
	print("Trailer S11 market ", garage().draft.market.card_ids(), " pick ", _pick)
	lens = Lens.attach(self)
	lens.set_view(Vector2(640, 360), 1.0)
	hover_at(Vector2(-4000, -4000))


func timeline() -> void:
	var market := garage().draft.market
	# Very slow push-in, top-anchored, under the screen margins: no text is
	# ever cut by the frame edge.
	lens.move(Vector2(640, 360.0 / 1.03), 1.03, duration - 0.3, Tween.TRANS_LINEAR)
	var ids := market.free_ids()
	# b1-b2: the pointer glides over the cards (hover lift) up to the pick.
	var t := b(1) - 0.25
	for id in ids:
		if id == _pick:
			break
		await at(t)
		hover_at(Lens.center_of(market.view_of(id)))
		t += 0.4
	await at(b(4) - 0.10)
	await click(market.view_of(_pick), 0.1)
	await at(b(6) - 0.10)
	await click(garage().draft.pick_button, 0.14)
	await frames(2)
	if market.selected_id == _pick:  # the click missed: pick through the screen
		garage().pick(_pick)
	await wait(0.3)
	hover_at(Vector2(-4000, -4000))


## Market card of upgrade [param kind] (value [param value] if any), else the first free one.
func _find_card(kind: String, value: int) -> String:
	var market := garage().draft.market
	var fallback := ""
	for id in market.free_ids():
		var card: Dictionary = market.view_of(id).card
		var text := JSON.stringify(card)
		if fallback == "" and text.contains(kind):
			fallback = id
		if text.contains(kind) and (int(card.get("value", card.get("speed", -1))) == value or text.contains("%s_%d" % [kind, value]) or text.contains("%s%d" % [kind, value])):
			return id
	return fallback if fallback != "" else market.free_ids()[0]
