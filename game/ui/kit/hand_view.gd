class_name HandView
extends Control
## A hand of [CardView]s laid out as a fan or a row, with selection,
## max-selection, keyboard support (←/→ to move, Espace/Entrée to toggle,
## 1–9 to toggle by position), animated reflow and fly-in / fly-out helpers.
##
## [codeblock]
## hand.set_cards(snapshot.hand)                 # Array of card wire dicts
## hand.max_selection = gear
## hand.set_disabled_ids(["p0_c03"], "Les cartes Chaleur ne se jouent pas.")
## hand.selection_changed.connect(func(ids): ...)
## await hand.fly_out("p0_c05", discard_badge.get_global_rect().get_center())
## await hand.fly_in(new_card, deck_badge.get_global_rect().get_center())
## [/codeblock]

signal selection_changed(ids: Array[String])
signal card_clicked(id: String)

enum Layout { FAN, ROW }

## Fan (arc, overlapping) or straight row.
@export var layout: Layout = Layout.FAN:
	set(value):
		layout = value
		reflow()
## Card size class for new cards.
@export var card_size: CardView.Size = CardView.Size.M
## Maximum number of selected cards (0 = selection off, -1 = unlimited).
@export var max_selection: int = -1:
	set(value):
		max_selection = value
		_trim_selection()

var _views: Array[CardView] = []
var _selected: Array[String] = []
var _cursor: int = -1
var _reflow_tween: Tween


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_PASS
	clip_contents = false
	resized.connect(reflow.bind(false))
	focus_exited.connect(func() -> void: _set_cursor(-1))


## Replaces the hand with [param cards] (wire dicts). Keeps selection of ids still present.
func set_cards(cards: Array) -> void:
	for v: CardView in _views:
		v.queue_free()
	_views.clear()
	for c: Variant in cards:
		if c is Dictionary:
			_views.append(_add_view(c))
	_selected = _selected.filter(func(id: String) -> bool: return _index_of(id) >= 0)
	_refresh_states()
	reflow(false)


## Card ids currently shown, in order.
func card_ids() -> Array[String]:
	var out: Array[String] = []
	for v: CardView in _views:
		out.append(v.card_id())
	return out


## The view of card [param id] (null if absent).
func view_of(id: String) -> CardView:
	var i := _index_of(id)
	return _views[i] if i >= 0 else null


## Selected card ids, in hand order.
func selected_ids() -> Array[String]:
	var out: Array[String] = []
	for id in card_ids():
		if id in _selected:
			out.append(id)
	return out


## Sets the selection (ignores unknown/disabled ids, respects max_selection).
func set_selected(ids: Array) -> void:
	_selected.clear()
	for id: Variant in ids:
		var v := view_of(str(id))
		if v != null and not v.disabled:
			_selected.append(str(id))
	_trim_selection()
	_refresh_states()
	selection_changed.emit(selected_ids())


## Clears the selection.
func clear_selection() -> void:
	set_selected([])


## Disables [param ids] (dim + no selection); [param reason] becomes their tooltip.
func set_disabled_ids(ids: Array, reason: String = "") -> void:
	for v: CardView in _views:
		v.disabled = v.card_id() in ids
		if v.disabled and reason != "":
			v.tooltip_text = v.tooltip_text + "\n" + reason if v.tooltip_text != "" else reason
	_selected = _selected.filter(func(id: String) -> bool: return not (id in ids))
	_refresh_states()


## Highlights [param ids] (informative outline, e.g. discardable cards).
func set_highlighted_ids(ids: Array) -> void:
	for v: CardView in _views:
		v.highlighted = v.card_id() in ids


## Toggles selection of [param id] (as a click would).
func toggle(id: String) -> void:
	var v := view_of(id)
	if v == null or v.disabled or max_selection == 0:
		return
	if id in _selected:
		_selected.erase(id)
		_sfx(&"card_deselect")
	else:
		if max_selection == 1:
			_selected.clear()
		elif max_selection > 0 and _selected.size() >= max_selection:
			_sfx(&"ui_error")
			return
		_selected.append(id)
		_sfx(&"card_select")
	_refresh_states()
	selection_changed.emit(selected_ids())


## Animates every card to its slot ([param animate] false = snap).
func reflow(animate: bool = true) -> void:
	if _reflow_tween != null:
		_reflow_tween.kill()
		_reflow_tween = null
	var slots := _slots(_views.size())
	if animate and is_inside_tree():
		_reflow_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in _views.size():
		var v := _views[i]
		var slot: Transform2D = slots[i]
		v.z_index = i
		if _reflow_tween != null:
			_reflow_tween.tween_property(v, ^"position", slot.origin, Look.T_MED)
			_reflow_tween.tween_property(v, ^"rotation", slot.get_rotation(), Look.T_MED)
		else:
			v.position = slot.origin
			v.rotation = slot.get_rotation()


## Adds [param card] flying from [param from_global] into its slot. Awaitable.
func fly_in(card: Dictionary, from_global: Vector2, flip_on_arrival: bool = false) -> void:
	var v := _add_view(card)
	v.face_up = not flip_on_arrival
	_views.append(v)
	var slots := _slots(_views.size())
	v.global_position = from_global - v.size * 0.5
	v.rotation = 0.0
	v.scale = Vector2.ONE * 0.6
	reflow()
	if _reflow_tween != null:
		_reflow_tween.kill()
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var seconds := _motion(0.38)
	for i in _views.size():
		var slot: Transform2D = slots[i]
		tw.tween_property(_views[i], ^"position", slot.origin, seconds)
		tw.tween_property(_views[i], ^"rotation", slot.get_rotation(), seconds)
	tw.tween_property(v, ^"scale", Vector2.ONE, seconds)
	_sfx(&"card_draw")
	await tw.finished
	if flip_on_arrival:
		await v.flip(true)
	_refresh_states()


## Removes card [param id], flying it to [param to_global]. Awaitable.
func fly_out(id: String, to_global: Vector2) -> void:
	var i := _index_of(id)
	if i < 0:
		return
	var v := _views[i]
	_views.remove_at(i)
	_selected.erase(id)
	v.z_index = 100
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reflow()
	var seconds := _motion(0.34)
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(v, ^"global_position", to_global - v.size * 0.3, seconds)
	tw.tween_property(v, ^"scale", Vector2.ONE * 0.6, seconds)
	tw.tween_property(v, ^"rotation", 0.0, seconds)
	tw.tween_property(v, ^"modulate:a", 0.0, seconds).set_delay(seconds * 0.6)
	_sfx(&"card_play")
	await tw.finished
	v.queue_free()
	selection_changed.emit(selected_ids())


func _gui_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or _views.is_empty():
		return
	match key.keycode:
		KEY_LEFT:
			_set_cursor(maxi(0, _cursor - 1) if _cursor >= 0 else 0)
		KEY_RIGHT:
			_set_cursor(mini(_views.size() - 1, _cursor + 1))
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			if _cursor >= 0:
				toggle(_views[_cursor].card_id())
		_:
			var n := key.keycode - KEY_1
			if n < 0 or n >= mini(9, _views.size()):
				return
			_set_cursor(n)
			toggle(_views[n].card_id())
	accept_event()


func _add_view(card: Dictionary) -> CardView:
	var v := CardView.make(card, card_size)
	v.pivot_offset = Vector2(v.size.x * 0.5, v.size.y)
	v.clicked.connect(_on_view_clicked)
	add_child(v)
	return v


func _on_view_clicked(v: CardView) -> void:
	grab_focus()
	_set_cursor(_views.find(v))
	card_clicked.emit(v.card_id())
	toggle(v.card_id())


func _set_cursor(i: int) -> void:
	_cursor = i
	for j in _views.size():
		var focused := j == _cursor and has_focus()
		_views[j].glow = Color(Look.TEXT, 0.5) if focused else Color.TRANSPARENT


func _refresh_states() -> void:
	for v: CardView in _views:
		v.selected = v.card_id() in _selected


func _trim_selection() -> void:
	if max_selection >= 0:
		while _selected.size() > max_selection:
			_selected.pop_front()
	_refresh_states()


func _index_of(id: String) -> int:
	for i in _views.size():
		if _views[i].card_id() == id:
			return i
	return -1


## Slot transforms (origin = top-left of the card) for [param n] cards.
func _slots(n: int) -> Array[Transform2D]:
	var out: Array[Transform2D] = []
	if n == 0:
		return out
	var card := CardView.size_of(card_size)
	var gap := 10.0
	var full := n * card.x + (n - 1) * gap
	var step := card.x + gap
	if full > size.x and n > 1:
		step = (size.x - card.x) / (n - 1)
	var total := card.x + step * (n - 1)
	var left := (size.x - total) * 0.5
	var max_drop := 10.0 if layout == Layout.FAN else 0.0
	var base_y := size.y - card.y - max_drop
	for i in n:
		var t := 0.0 if n == 1 else (float(i) / (n - 1)) * 2.0 - 1.0
		var angle := 0.0
		var drop := 0.0
		if layout == Layout.FAN:
			angle = deg_to_rad(3.2) * t * minf(n, 7.0) * 0.5
			drop = t * t * max_drop * minf(n, 7.0) / 7.0
		out.append(Transform2D(angle, Vector2(left + step * i, base_y + drop)))
	return out


func _motion(seconds: float) -> float:
	var look := get_node_or_null(^"/root/Look")
	return float(look.call(&"motion", seconds)) if look != null else seconds


func _sfx(cue: StringName) -> void:
	var sfx := get_node_or_null(^"/root/Sfx")
	if sfx != null and sfx.has_method(&"play"):
		sfx.call(&"play", cue)
