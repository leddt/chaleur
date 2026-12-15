extends "res://presentation/race/beats_base.gd"
## Card beats: reveals, flips, Speed total, Heat paid / cooled, discards,
## draws, Garage symbols. Every consequence is shown where it happens: in
## the "Cartes jouées" strip, the cockpit counters and the hand.

## Sound of a card flipped from the deck, by cause (others: card_flip).
const _FLIP_CUES := {"stress": &"stress", "boost": &"boost", "plus": &"card_flip"}
## Sound of a Garage symbol used, by kind (others: card_play).
const _SYMBOL_CUES := {
	"salvage": &"card_shuffle", "reduce_stress": &"card_discard", "scrap": &"card_discard",
	"accelerate": &"boost", "adjust_limit": &"card_play", "slipstream": &"slipstream", "cooldown": &"cooldown",
}


func beat_cards_revealed(ev: Dictionary) -> void:
	var p := int(ev.get("p", -1))
	if hud.strip.player() != p:
		hud.strip.begin(p, name_of(p), color_of(p))
	hud.strip.clear_cards()
	hud.strip.add_cards(ev.get("cards", []), instant())
	sfx(&"card_flip")
	await hud.strip.reveal_all(director.call(&"seconds", 0.16))
	await wait(0.25)
	await shot("reveal")


func beat_flip(ev: Dictionary) -> void:
	var p := int(ev.get("p", -1))
	var cause := str(ev.get("cause", ""))
	var result: Variant = ev.get("result")
	var discarded: Array = ev.get("discarded", [])
	sfx(_FLIP_CUES.get(cause, &"card_flip"))
	caption(ev)
	if hand_shown(p) and not discarded.is_empty() and not instant():
		await CardFly.fly_many(hud.fx_layer, discarded, hud.cockpit.deck_center(), hud.cockpit.discard_center(),
			{"seconds": 0.32, "stagger": 0.07, "arc": 60.0})
	if cause == "stress":
		var res: Dictionary = result if result is Dictionary else {}
		hud.strip.mark_resolved(str(ev.get("source", "")), int(res.get("speed", 0)), not instant(), str(res.get("id", "")))
	elif result is Dictionary:
		if cause == "fallback":
			hud.strip.replace_card(str(ev.get("source", "")), result)
		else:
			hud.strip.add_flipped(result, not instant())
	await wait(0.45)


func beat_speed_total(ev: Dictionary) -> void:
	hud.strip.set_speed(int(ev.get("speed", 0)), hud.strip.in_card_order(ev.get("parts", [])), not instant())
	await wait(0.2)


func beat_speed_chosen(ev: Dictionary) -> void:
	hud.strip.mark_chosen(str(ev.get("card", "")), int(ev.get("speed", 0)))
	sfx(&"card_select")
	caption(ev)
	await wait(0.35)


func beat_heat_paid(ev: Dictionary) -> void:
	var p := int(ev.get("p", -1))
	var amount := int(ev.get("amount", 0))
	sfx(&"heat_pay")
	hud.standings.flash(p, Look.HEAT)
	if str(ev.get("cause", "")) == "shift":
		FloatText.spawn_beside(hud.fx_layer, R.heat_delta(-amount), Look.HEAT, beside_row(p, 12.0))
	elif is_cockpit(p):
		await fly_copies(CardFly.heat_card(), amount, hud.cockpit.engine_center(), hud.cockpit.discard_center())
	else:
		FloatText.spawn(hud.fx_layer, R.heat_delta(-amount), Look.HEAT, car_screen(p) + Vector2(0, -26))
	sync_counters()
	await wait(0.2)


func beat_cooldown(ev: Dictionary) -> void:
	var p := int(ev.get("p", -1))
	sfx(&"cooldown")
	caption(ev)
	var cards: Array = ev.get("cards", [])
	if hand_shown(p) and not cards.is_empty() and not instant():
		await hud.cockpit.hand.fly_out(str((cards[0] as Dictionary).get("id", "")), hud.cockpit.engine_center())
	elif not is_cockpit(p):
		FloatText.spawn(hud.fx_layer, R.ENGINE_PLUS, Look.COOLDOWN, car_screen(p) + Vector2(0, -26))
	sync_counters()
	await wait(0.25)


func beat_cost_paid(ev: Dictionary) -> void:
	sfx(&"heat_pay")
	caption(ev)
	await wait(0.3)


func beat_cost_fallback(ev: Dictionary) -> void:
	var replacement: Variant = ev.get("replacement")
	hud.strip.replace_card(str(ev.get("card", "")), replacement if replacement is Dictionary else {})
	caption(ev)
	sfx(&"ui_error")
	await wait(0.6)


func beat_direct_play(ev: Dictionary) -> void:
	var p := int(ev.get("p", -1))
	var card: Dictionary = ev.get("card", {}) if ev.get("card") is Dictionary else Session.card_face(str(ev.get("card", "")))
	if hand_shown(p) and not instant():
		await hud.cockpit.hand.fly_out(str(card.get("id", ev.get("card", ""))), hud.strip.card_center())
	hud.strip.add_flipped(card, not instant())
	sfx(&"card_play")
	caption(ev)
	await wait(0.35)


func beat_discard(ev: Dictionary) -> void:
	var p := int(ev.get("p", -1))
	var cards: Array = ev.get("cards", [])
	if str(ev.get("cause", "")) == "replenish":
		if is_cockpit(p) and not cards.is_empty() and not instant():
			await CardFly.fly_many(hud.fx_layer, cards, hud.strip.card_center(), hud.cockpit.discard_center(),
				{"seconds": 0.34, "stagger": 0.05, "arc": 30.0})
		hud.strip.modulate.a = 0.55
		sync_counters()
		return
	if cards.is_empty():
		return
	sfx(&"card_discard")
	caption(ev, R.discarded_caption(cards.size()))
	if hand_shown(p) and not instant():
		for c: Variant in cards:
			hud.cockpit.hand.fly_out(str((c as Dictionary).get("id", "")), hud.cockpit.discard_center())
		await wait(0.45)
	elif not instant():
		var from := car_screen(p)
		await CardFly.fly_many(hud.fx_layer, cards, from, from + Vector2(0, -60),
			{"seconds": 0.5, "stagger": 0.08, "scale_to": 0.4})
	sync_counters()


func beat_draw(ev: Dictionary) -> void:
	var p := int(ev.get("p", -1))
	sfx(&"card_shuffle" if bool(ev.get("reshuffled", false)) else &"card_draw")
	var cards: Array = ev.get("cards", [])
	if hand_shown(p) and not instant() and not cards.is_empty():
		for c: Variant in cards:
			await hud.cockpit.hand.fly_in(c, hud.cockpit.deck_center(), true)
	sync_counters()


func beat_cluttered(ev: Dictionary) -> void:
	var p := int(ev.get("p", -1))
	sfx(&"ui_error")
	await banner(R.CLUTTERED_TITLE, R.cluttered_sub(name_of(p)), Look.WARNING, 1.2)


func beat_symbol_used(ev: Dictionary) -> void:
	var p := int(ev.get("p", -1))
	var kind := str(ev.get("kind", ""))
	# A "+" already showed its card (and caption) in the `flip` beat before it.
	if kind == "plus":
		for c: Variant in ev.get("results", []):
			if c is Dictionary and not hud.strip.has_card(str((c as Dictionary).get("id", ""))):
				hud.strip.add_flipped(c, not instant())
		sync_counters()
		return
	caption(ev)
	sfx(_SYMBOL_CUES.get(kind, &"card_play"))
	match kind:
		"scrap":
			if is_cockpit(p) and not instant():
				await CardFly.fly_many(hud.fx_layer, ev.get("cards", []), hud.cockpit.deck_center(),
					hud.cockpit.discard_center(), {"seconds": 0.3, "stagger": 0.07})
		"salvage":
			if is_cockpit(p) and not instant():
				await CardFly.fly_many(hud.fx_layer, ev.get("cards", []), hud.cockpit.discard_center(),
					hud.cockpit.deck_center(), {"seconds": 0.34, "stagger": 0.07})
		"reduce_stress":
			if hand_shown(p) and not instant():
				for c: Variant in ev.get("cards", []):
					hud.cockpit.hand.fly_out(str((c as Dictionary).get("id", "")), hud.cockpit.discard_center())
	sync_counters()
	await wait(0.35)


func beat_refresh(ev: Dictionary) -> void:
	sfx(&"card_play")
	caption(ev, R.REFRESH_CAPTION)
	await wait(0.2)


## Refresh switched on / off: a click and a short caption (the row changes too).
func beat_refresh_toggled(ev: Dictionary) -> void:
	sfx(&"card_select" if bool(ev.get("on", true)) else &"card_deselect")
	caption(ev, R.refresh_toggled_caption(bool(ev.get("on", true))))
	await wait(0.15)
