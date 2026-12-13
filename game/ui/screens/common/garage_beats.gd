extends RefCounted
## Animation beats of the Garage screen, one per draft event (awaitable):
## a pick flies from the market to the driver's row, leftovers slide away,
## a new round is announced and dealt, ready drivers are checked.

const DraftView := preload("res://ui/screens/common/garage_draft_view.gd")
const FLIGHT := 0.6


static func play(screen: GarageScreen, ev: Dictionary) -> void:
	var draft := screen.draft
	match str(ev.get("type", "")):
		"draft_pick":
			await _pick(screen, draft, ev)
		"draft_discard":
			await draft.market.discard_leftovers()
			await _wait(screen, 0.25)
		"draft_round":
			await _round(screen, draft, ev)
		"draft_done":
			await _wait(screen, 0.5)
		"garage_ready":
			sfx(screen, &"plan_locked")
			var review := screen.review
			if review.visible:
				var g: Variant = Session.public_snapshot().get("garage")
				review.refresh((g as Dictionary).get("ready", []) if g is Dictionary else [])


static func _pick(screen: GarageScreen, draft: DraftView, ev: Dictionary) -> void:
	var p := int(ev["p"])
	var card: Dictionary = ev.get("card", {})
	var s := Session.seat(p)
	var color := Palette.player_color(s.color_index) if s != null else Look.MUSTARD
	var from: Rect2 = draft.market.take(str(card.get("id", "")), s.name if s != null else "", color)
	var to: Rect2 = draft.roster.next_slot_rect(p)
	sfx(screen, &"card_play")
	if from.size != Vector2.ZERO and to.size != Vector2.ZERO and not Settings.is_instant():
		await _fly(screen, card, from, to)
	draft.roster.add_pick(p, card)
	sfx(screen, &"card_select")
	var next := int(ev.get("next", -1))
	var picked: Array[int] = []
	var g: Variant = Session.public_snapshot().get("garage")
	var order: Array = []
	if g is Dictionary:
		order = (g as Dictionary).get("order", [])
	var round_number := int(ev.get("round", 1))
	for q: Variant in order:
		if int(q) == p or (next >= 0 and order.find(q) < order.find(next)):
			picked.append(int(q))
	if next >= 0:
		draft.order.set_state(round_number, 3, order, picked, next)
		draft.roster.set_turn(next, picked, Txt.UI.GARAGE_PICKING)


static func _round(screen: GarageScreen, draft: DraftView, ev: Dictionary) -> void:
	var r := int(ev.get("round", 1))
	draft.market.set_cards([])
	sfx(screen, &"card_shuffle")
	await KitBanner.play(screen, Txt.UI.garage_round(r, 3), Txt.UI.garage_order_hint(r), Look.MUSTARD, 0.8)
	draft.market.set_cards(ev.get("market", []), true)
	draft.order.set_state(r, 3, ev.get("order", []), [] as Array[int], int(ev.get("picker", -1)))
	draft.roster.set_turn(int(ev.get("picker", -1)), [] as Array[int], Txt.UI.GARAGE_PICKING)
	await _wait(screen, 0.5)
	await screen.demo_shot("round_%d" % r)


static func _fly(screen: Node, card: Dictionary, from: Rect2, to: Rect2) -> void:
	var v := CardView.make(card, CardView.Size.L)
	v.hover_lift = false
	v.top_level = true
	v.z_index = 40
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(v)
	v.global_position = from.position
	v.pivot_offset = Vector2.ZERO
	var target_scale := clampf(to.size.y / from.size.y, 0.12, 1.0)
	var dest := to.position + Vector2(to.size.x * 0.5 - from.size.x * target_scale * 0.5, 0)
	var t := Look.motion(FLIGHT)
	var tw := v.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(v, ^"global_position", dest, t)
	tw.tween_property(v, ^"scale", Vector2.ONE * target_scale, t)
	tw.tween_property(v, ^"modulate:a", 0.0, t * 0.3).set_delay(t * 0.7)
	await tw.finished
	v.queue_free()


static func _wait(screen: Node, seconds: float) -> void:
	var s := Settings.scaled_duration(seconds)
	if s > 0.0:
		await screen.get_tree().create_timer(s).timeout


static func sfx(screen: Node, cue: StringName) -> void:
	var node := screen.get_node_or_null(^"/root/Sfx")
	if node != null:
		node.call(&"play", cue)
