extends "res://trailer/trailer_shot_core.gd"
## Trailer shot, UI helpers (debug only; tools/trailer/README.md): routes,
## real clicks through the input pipeline, buttons, typing, overlay cards and
## fades. Lifecycle and clock: trailer_shot_core.gd.

const TitleCard := preload("res://trailer/title_card.gd")

var _overlay: CanvasLayer


# --- Screens and UI ----------------------------------------------------------

## Opens a route (Router.go) and waits for the end of the transition.
func go(route: StringName, params: Dictionary = {}) -> bool:
	while Router.is_busy():
		await get_tree().process_frame
	return await Router.go(route, params)


## Real click: mouse motion + press + release at the centre of [param target]
## (hover and pressed visuals, the same signals as a player's click).
func click(target: Control, hold: float = 0.08) -> void:
	if target == null:
		push_warning("Trailer %s: click on null" % id)
		return
	var pos := target.get_global_rect().get_center()
	hover_at(pos)
	await frames(1)
	_mouse_button(pos, true)
	await wait(hold)
	_mouse_button(pos, false)


## Moves the (invisible) mouse to a canvas position (hover effects).
func hover_at(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	get_viewport().push_input(ev, true)


## Emits [param button]'s pressed signal (no visuals; same callbacks as a click).
func press(button: BaseButton) -> void:
	if button != null and not button.disabled:
		button.pressed.emit()


## First visible BaseButton under [param root] (current screen by default)
## whose text contains [param text].
func find_button(text: String, root: Node = null) -> BaseButton:
	return find_first(func(n: Node) -> bool:
		return n is BaseButton and (n as BaseButton).is_visible_in_tree() and str(n.get(&"text")).contains(text), root)


## Types [param text] into [param field] one character at a time.
func type_into(field: LineEdit, text: String, per_char: float = 0.06) -> void:
	field.grab_focus()
	field.text = ""
	for ch in text:
		field.insert_text_at_caret(ch)
		await wait(per_char)
	field.text_changed.emit(field.text)


## Overlay layer above every screen (cards, fades); survives scene changes.
func overlay() -> CanvasLayer:
	if _overlay == null:
		_overlay = CanvasLayer.new()
		_overlay.layer = 90
		add_child(_overlay)
	return _overlay


## A title card over the footage (spec: title_card.gd); call play_in() on it.
func add_card(spec: Dictionary) -> TitleCard:
	var card := TitleCard.new()
	card.configure(spec)
	overlay().add_child(card)
	return card


## Black veil from alpha [param from] to [param to] over [param seconds].
func fade(from: float, to: float, seconds: float) -> void:
	var veil := ColorRect.new()
	veil.color = Color(0, 0, 0, from)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay().add_child(veil)
	await create_tween().tween_property(veil, ^"color:a", to, seconds).finished
	if to <= 0.0:
		veil.queue_free()


func _mouse_button(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	get_viewport().push_input(ev, true)
