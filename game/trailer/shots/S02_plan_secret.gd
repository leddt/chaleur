extends "res://trailer/trailer_shot.gd"
## S02 (bars 3-4, 8 beats): « Ton plan reste secret. » Limoilou, Léa vs a bot
## (scenario plan_2p). Close on the cockpit (shifter + hand), the frame drifts
## right with the action: b1 the lever clacks into 3rd, b3 b4 b5 one card goes
## up per beat (real clicks), b7 « Valider mon plan » is clicked.
## 1 s handle before b1 and after the last beat: shot b1 = footage 1.0 s.

const Lens := preload("res://trailer/shots/_strategy_lens.gd")
const HANDLE := 1.0
const BEAT := 60.0 / 144.0

var lens: Node
var _cmd: Dictionary = {}


func _init() -> void:
	bpm = 144.0
	duration = HANDLE + 8.0 * BEAT + HANDLE + 0.1


func setup() -> void:
	await open_scenario("plan_2p")
	lens = Lens.attach(self)
	release_flow()  # the bot plans (off camera), then Léa is asked
	await wait_until(func() -> bool: return race() != null and race().plan.is_open() and race().plan.player == 0, 10.0)
	_cmd = _three_card_plan()
	print("Trailer S02: plan ", _cmd)
	# The lever starts one gear below, so b1 shows the clack into the planned gear.
	race().plan.set_gear(int(_cmd["gear"]) - 1)
	cam_lock()
	_frame_board(2.0)  # Léa's car and the ghost of her plan, above the cockpit
	await wait(0.6)
	lens.set_view(Vector2(400, 500), 1.6)


## Shot beat n (1-based) in footage seconds.
func b(n: float) -> float:
	return HANDLE + (n - 1.0) * BEAT


func timeline() -> void:
	var pc := race().plan
	var hand: HandView = race().hud.cockpit.hand
	# Slow push while drifting right with the action (lever → hand → Valider).
	lens.move(Vector2(410, 510), 1.68, b(5) - 0.2)
	cam_drift(Vector2.ZERO, 0.03)
	await at(b(1) - 0.05)
	pc.set_gear(int(_cmd["gear"]))
	var cards: Array = _cmd["cards"]
	for i in cards.size():
		await at(b(3 + i) - 0.10)  # the card lifts on the beat (press + 0.08 s hold)
		await click(hand.view_of(str(cards[i])))
		if not str(cards[i]) in hand.selected_ids():
			pc.select_cards(hand.selected_ids() + [str(cards[i])])
	lens.move(Vector2(880, 510), 1.7, b(7) - b(5) - 0.15)
	await at(b(7) - 0.10)
	await click(race().hud.action.primary_button(), 0.15)
	await frames(2)
	if pc.is_open():
		pc.submit()
	lens.move(Vector2(880, 500), 1.6, 1.6)


## Board camera on Léa's car and where her plan lands, placed in the part of
## the board the lens keeps on screen (above the cockpit).
func _frame_board(zoom_k: float) -> void:
	var c := cam()
	var z := c.fit_zoom() * zoom_k
	var mid := car_point(0)
	var want := Vector2(700, 330)
	c.move(mid - (want - c.view_rect().get_center()) / z, z, 0.0)


## A legal 3-card plan for Léa: the bot's choice when it shifts into 3rd or
## 4th from a lower gear, else 3rd with the bot's best 3 cards.
func _three_card_plan() -> Dictionary:
	var c := decide(0)
	if str(c.get("type", "")) == "plan" and (c["cards"] as Array).size() == 3 and int(c["gear"]) == 3:
		return c
	var hand: HandView = race().hud.cockpit.hand
	var picks: Array = []
	for id: String in _playable_ids(hand):
		if picks.size() < 3:
			picks.append(id)
	return {"type": "plan", "gear": 3, "cards": picks}


func _playable_ids(hand: HandView) -> Array[String]:
	var out: Array[String] = []
	for v: Node in hand.find_children("*", "CardView", true, false):
		var id := (v as CardView).card_id()
		if not (v as CardView).card.get("kind", "") in ["heat", "stress"]:
			out.append(id)
	return out
