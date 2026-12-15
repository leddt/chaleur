extends PanelContainer
## Public "Cartes jouées" strip over the bottom of the board (DESIGN §5.2):
## the active player's revealed cards, Stress / "+" flips, chosen values and
## the running Speed total.

const R := preload("res://ui/text/txt_race.gd")
const CARD_SIZE := CardView.Size.S

var _dot: ColorRect
var _title: Label
var _cards: HBoxContainer
var _speed_value: Label
var _speed_parts: Label
var _views: Dictionary = {} ## card id -> CardView
var _alias: Dictionary = {} ## flipped card id -> id of the Stress card it resolved
var _player := -1


func _init() -> void:
	theme_type_variation = &"Glass"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	add_child(row)
	var left := VBoxContainer.new()
	left.add_theme_constant_override(&"separation", 4)
	row.add_child(left)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 6)
	left.add_child(head)
	_dot = ColorRect.new()
	_dot.custom_minimum_size = Vector2(8, 16)
	_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_dot)
	_title = Label.new()
	_title.theme_type_variation = &"Eyebrow"
	head.add_child(_title)
	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override(&"separation", 6)
	_cards.custom_minimum_size = Vector2(0, CardView.size_of(CARD_SIZE).y)
	left.add_child(_cards)
	var sep := VSeparator.new()
	row.add_child(sep)
	var speed := VBoxContainer.new()
	speed.alignment = BoxContainer.ALIGNMENT_CENTER
	speed.add_theme_constant_override(&"separation", -6)
	speed.custom_minimum_size = Vector2(84, 0)
	row.add_child(speed)
	var cap := Label.new()
	cap.text = R.SPEED_CAPTION
	cap.theme_type_variation = &"Eyebrow"
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed.add_child(cap)
	_speed_value = Label.new()
	_speed_value.theme_type_variation = &"BigNumber"
	_speed_value.add_theme_font_size_override(&"font_size", Look.FS_XXL)
	_speed_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed.add_child(_speed_value)
	_speed_parts = Label.new()
	_speed_parts.theme_type_variation = &"Caption"
	_speed_parts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed.add_child(_speed_parts)
	visible = false


## Starts the strip for [param p] (clears the cards).
func begin(p: int, player_name: String, color: Color) -> void:
	_player = p
	_dot.color = color
	_title.text = R.played_title(player_name).to_upper()
	clear_cards()
	set_speed(-1)
	visible = true


func player() -> int:
	return _player


func clear_cards() -> void:
	for c in _cards.get_children():
		_cards.remove_child(c)
		c.queue_free()
	_views.clear()
	_alias.clear()


## Adds cards (face down unless [param face_up]).
func add_cards(cards: Array, face_up: bool) -> void:
	for c: Variant in cards:
		if c is Dictionary:
			_add(c, face_up)


## Turns every face-down card over, one after the other.
func reveal_all(step_seconds: float) -> void:
	for v: CardView in _views.values():
		if not v.face_up:
			if step_seconds > 0.0 and is_inside_tree():
				v.flip(true)
				await get_tree().create_timer(step_seconds).timeout
			else:
				v.face_up = true


## Adds a card flipped onto the strip (boost / "+" result), popping in.
func add_flipped(card: Dictionary, animate: bool) -> CardView:
	var known: CardView = _views.get(str(card.get("id", "")))
	if known != null:
		return known
	var v := _add(card, true)
	v.glow = Color(Look.BOOST, 0.0)
	if animate and is_inside_tree():
		v.pop()
	return v


## Shows the value a Stress card resolved to ([param result_id]: the flipped
## card, which then counts at the Stress card's place in the Speed formula).
func mark_resolved(source_id: String, speed: int, animate: bool, result_id: String = "") -> void:
	var v: CardView = _views.get(source_id)
	if v == null:
		return
	if result_id != "":
		_alias[result_id] = source_id
	v.resolved_speed = speed
	if animate and is_inside_tree():
		v.pop()


## Highlights the chosen value of a multi-speed card.
func mark_chosen(card_id: String, speed: int) -> void:
	var v: CardView = _views.get(card_id)
	if v != null:
		v.chosen_speed = speed


## Replaces a card (fallback) or removes it when [param replacement] is empty.
func replace_card(card_id: String, replacement: Dictionary) -> void:
	var v: CardView = _views.get(card_id)
	if v == null:
		return
	_views.erase(card_id)
	if replacement.is_empty():
		v.queue_free()
		return
	v.card = replacement
	var new_id := str(replacement.get("id", card_id))
	v.set_meta(&"card_id", new_id)
	_views[new_id] = v


## Running Speed total (-1 = unknown yet). [param parts] = speed_total parts.
func set_speed(speed: int, parts: Array = [], animate: bool = false) -> void:
	_speed_value.text = "—" if speed < 0 else str(speed)
	var bits: PackedStringArray = []
	for part: Variant in parts:
		if part is Dictionary:
			bits.append(str(int(part.get("value", 0))))
	_speed_parts.text = " + ".join(bits) if bits.size() > 1 else ""
	if animate and is_inside_tree() and speed >= 0:
		_speed_value.pivot_offset = _speed_value.size * 0.5
		var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_speed_value, ^"scale", Vector2.ONE * 1.3, 0.08)
		tw.tween_property(_speed_value, ^"scale", Vector2.ONE, 0.22)


## [param parts] (speed_total parts) sorted like the cards on the strip, so
## "3 + 0 + 2" reads left to right; other sources (Adrenaline…) stay last.
func in_card_order(parts: Array) -> Array:
	var order := {}
	var i := 0
	for v in _cards.get_children():
		order[str(v.get_meta(&"card_id", ""))] = i
		i += 1
	var keyed: Array = []
	for k in parts.size():
		var part: Variant = parts[k]
		var src := str((part as Dictionary).get("source", "")) if part is Dictionary else ""
		src = str(_alias.get(src, src))
		keyed.append([int(order.get(src, 1000 + k)), k, part])
	keyed.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	return keyed.map(func(e: Array) -> Variant: return e[2])


## Global centre of a card (or of the strip) for flights.
func card_center(card_id: String = "") -> Vector2:
	var v: CardView = _views.get(card_id)
	if v != null:
		return v.get_global_rect().get_center()
	return _cards.get_global_rect().get_center() if visible else get_global_rect().get_center()


func has_card(card_id: String) -> bool:
	return _views.has(card_id)


func card_ids() -> Array[String]:
	var out: Array[String] = []
	for k: String in _views.keys():
		out.append(k)
	return out


func _add(card: Dictionary, face_up: bool) -> CardView:
	var v := CardView.make(card, CARD_SIZE, face_up)
	v.hover_lift = false
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	_cards.add_child(v)
	var id := str(card.get("id", "c%d" % _views.size()))
	v.set_meta(&"card_id", id)
	_views[id] = v
	return v
