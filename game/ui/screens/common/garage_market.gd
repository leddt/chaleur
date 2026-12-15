extends HFlowContainer
## Garage draft market: the face-up upgrade cards (CardView L, short rules on
## the card, full rules in the tooltip). Picked cards stay in place, dimmed
## and tagged with the picker's name, until the round ends.

signal selection_changed(card_id: String)
signal pick_requested(card_id: String)

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const DOUBLE_CLICK := 0.4

## When false, clicks do nothing (bot / other player picking).
var selectable := false:
	set(value):
		selectable = value
		for v in _views.values():
			(v as CardView).hover_lift = value and not (v as CardView).dim
var selected_id := ""
var _views: Dictionary[String, CardView] = {}
var _order: Array[String] = []
var _last_click := {"id": "", "t": 0.0}


func _init() -> void:
	alignment = FlowContainer.ALIGNMENT_CENTER
	add_theme_constant_override(&"h_separation", 14)
	add_theme_constant_override(&"v_separation", 14)


## Replaces the market. [param animate]: cards are dealt in one after another.
func set_cards(cards: Array, animate: bool = false) -> void:
	for c in get_children():
		c.queue_free()
	_views.clear()
	_order.clear()
	selected_id = ""
	var i := 0
	for card: Variant in cards:
		var d := card as Dictionary
		var slot := Control.new()
		slot.custom_minimum_size = CardView.size_of(CardView.Size.L)
		add_child(slot)
		var v := CardView.make(d, CardView.Size.L)
		v.hover_lift = selectable
		v.clicked.connect(_on_clicked)
		slot.add_child(v)
		var id := str(d.get("id", ""))
		_views[id] = v
		_order.append(id)
		if animate:
			_deal(v, i)
		i += 1


func card_ids() -> Array[String]:
	return _order.duplicate()


## Cards still available (not taken this round).
func free_ids() -> Array[String]:
	return _order.filter(func(id: String) -> bool: return not _views[id].dim)


func view_of(id: String) -> CardView:
	return _views.get(id)


func select(id: String) -> void:
	if id != "" and (not _views.has(id) or _views[id].dim):
		return
	selected_id = id
	for k: String in _views:
		_views[k].selected = k == id
	selection_changed.emit(id)


## ←/→ through the free cards.
func move_selection(step: int) -> void:
	var free := free_ids()
	if free.is_empty():
		return
	var i := free.find(selected_id)
	i = 0 if i < 0 else posmod(i + step, free.size())
	select(free[i])


## Marks [param id] as taken by a driver; returns the card's global rect
## before it was dimmed (flight start of the pick animation).
func take(id: String, driver: String, color: Color) -> Rect2:
	var v: CardView = _views.get(id)
	if v == null:
		return Rect2()
	var rect := v.get_global_rect()
	if selected_id == id:
		select("")
	v.selected = false
	v.dim = true
	v.hover_lift = false
	var tag := Ui.color_chip(driver, color, Look.FS_M)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.position = Vector2(10, v.size.y * 0.5 - 16)
	tag.custom_minimum_size = Vector2(v.size.x - 20, 0)
	v.get_parent().add_child(tag)
	tag.modulate.a = 0.0
	create_tween().tween_property(tag, ^"modulate:a", 1.0, Look.motion(Look.T_MED))
	return rect


## End of round: the cards nobody took slide away.
func discard_leftovers() -> void:
	var tw: Tween = null
	for id in free_ids():
		var v := _views[id]
		tw = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(v, ^"position:y", 60.0, Look.motion(0.4))
		tw.tween_property(v, ^"modulate:a", 0.0, Look.motion(0.4))
	if tw != null and tw.is_running():
		await tw.finished


func _deal(v: CardView, i: int) -> void:
	v.modulate.a = 0.0
	v.position = Vector2(0, -40)
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(v, ^"modulate:a", 1.0, Look.motion(0.3)).set_delay(Look.motion(0.07 * i))
	tw.tween_property(v, ^"position:y", 0.0, Look.motion(0.4)).set_delay(Look.motion(0.07 * i))


func _on_clicked(v: CardView) -> void:
	if not selectable or v.dim:
		return
	var id := v.card_id()
	var now := Time.get_ticks_msec() / 1000.0
	var is_double: bool = _last_click["id"] == id and now - float(_last_click["t"]) < DOUBLE_CLICK
	_last_click = {"id": id, "t": now}
	select(id)
	if is_double:
		pick_requested.emit(id)
