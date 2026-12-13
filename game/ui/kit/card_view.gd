class_name CardView
extends Control
## One card, drawn in code from the card wire dictionary (DESIGN §3.1):
## speed / heat / stress / starter / upgrade, symbol chips with amounts,
## multi-speed values, title; or face down.
##
## [codeblock]
## var cv := CardView.make(card_dict, CardView.Size.M)
## cv.selected = true
## await cv.flip()          # animated turn-over
## cv.resolved_speed = 3    # badge on a resolved Stress card
## [/codeblock]
## The control's rect never moves; the visual (lift on hover/selection, flip)
## is animated on an inner face, so containers and [HandView] stay stable.

signal clicked(view: CardView)
signal hovered(view: CardView, inside: bool)

enum Size { S, M, L }

const CardFace := preload("res://ui/kit/card_face.gd")
const SIZES := {Size.S: Vector2(76, 108), Size.M: Vector2(104, 148), Size.L: Vector2(150, 214)}

## Card wire dictionary. Changing it redraws.
var card: Dictionary = {}:
	set(value):
		card = value
		_sync()
## Face up (true) or back (false). Use [method flip] to animate.
var face_up: bool = true:
	set(value):
		face_up = value
		_sync()
## Selected: lifted + mustard outline.
var selected: bool = false:
	set(value):
		selected = value
		_sync()
		_animate_lift()
## Highlighted: informative outline (e.g. "can be discarded").
var highlighted: bool = false:
	set(value):
		highlighted = value
		_sync()
## Disabled: desaturated, ignores clicks, no hover lift.
var disabled: bool = false:
	set(value):
		disabled = value
		mouse_default_cursor_shape = Control.CURSOR_ARROW if value else Control.CURSOR_POINTING_HAND
		_sync()
## Dim: pushed back visually (not the focus right now) but still interactive.
var dim: bool = false:
	set(value):
		dim = value
		_sync()
## Pulsing glow colour (transparent = no glow).
var glow: Color = Color.TRANSPARENT:
	set(value):
		glow = value
		_sync_glow()
## Value a Stress card resolved to (-1 = none): drawn as a badge.
var resolved_speed: int = -1:
	set(value):
		resolved_speed = value
		_sync()
## Chosen value of a multi-speed card (-1 = none): highlighted.
var chosen_speed: int = -1:
	set(value):
		chosen_speed = value
		_sync()
## Whether hovering lifts the card.
var hover_lift: bool = true

var size_class: Size = Size.M
var _face: CardFace
var _hover: bool = false
var _lift_tween: Tween
var _glow_tween: Tween


## Creates a card view of size class [param size_id].
static func make(card_data: Dictionary, size_id: Size = Size.M, up: bool = true) -> CardView:
	var cv := CardView.new()
	cv.set_size_class(size_id)
	cv.face_up = up
	cv.card = card_data
	return cv


## Pixel size of a size class.
static func size_of(size_id: Size) -> Vector2:
	return SIZES[size_id]


func _init() -> void:
	_face = CardFace.new()
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_face, false, Node.INTERNAL_MODE_FRONT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	set_size_class(Size.M)


## Sets the card size (S 76×108, M 104×148, L 150×214).
func set_size_class(size_id: Size) -> void:
	size_class = size_id
	var px: Vector2 = SIZES[size_id]
	custom_minimum_size = px
	size = px
	_face.size = px
	_face.pivot_offset = px * 0.5
	_face.position = Vector2(0, -_lift_amount())
	_sync()


## Card id from the wire dict ("" for face-down placeholders).
func card_id() -> String:
	return str(card.get("id", ""))


## Animated turn-over. Pass [param to_face_up] to force the final side.
func flip(to_face_up: Variant = null) -> void:
	var target: bool = (not face_up) if to_face_up == null else bool(to_face_up)
	var half := _motion(0.14)
	if half <= 0.0:
		face_up = target
		return
	var tw := create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_property(_face, ^"scale", Vector2(0.0, 1.06), half).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: face_up = target)
	tw.tween_property(_face, ^"scale", Vector2.ONE, half).set_ease(Tween.EASE_OUT)
	await tw.finished


## Short scale "pop" (e.g. when a value is revealed).
func pop() -> void:
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_face, ^"scale", Vector2.ONE * 1.12, _motion(0.1))
	tw.tween_property(_face, ^"scale", Vector2.ONE, _motion(0.18))
	await tw.finished


func _ready() -> void:
	_sync_glow()


func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(self)
		accept_event()


func _make_custom_tooltip(for_text: String) -> Object:
	return KitTooltip.build(for_text)


func _on_hover(inside: bool) -> void:
	_hover = inside
	hovered.emit(self, inside)
	_face.raised = inside and not disabled
	_face.queue_redraw()
	_animate_lift()


func _lift_amount() -> float:
	var s := size.y / CardFace.BASE_HEIGHT
	if selected:
		return 18.0 * s
	if _hover and hover_lift and not disabled:
		return 10.0 * s
	return 0.0


func _animate_lift() -> void:
	if _lift_tween != null:
		_lift_tween.kill()
	if not is_inside_tree():
		_face.position.y = -_lift_amount()
		return
	_lift_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_lift_tween.tween_property(_face, ^"position:y", -_lift_amount(), Look.T_FAST)


func _sync() -> void:
	if _face == null:
		return
	_face.card = card
	_face.face_up = face_up
	_face.resolved_speed = resolved_speed
	_face.chosen_speed = chosen_speed
	_face.raised = selected or (_hover and not disabled)
	var def_id := str(card.get("title", card.get("def", "")))
	_face.title_text = Txt.card_title(def_id) if def_id != "" else ""
	_face.rules_text = Txt.card_rules_short(card) if size_class == Size.L and face_up else ""
	if selected:
		_face.outline_color = Look.SELECTION
	elif highlighted:
		_face.outline_color = Look.INFO
	else:
		_face.outline_color = Color.TRANSPARENT
	if disabled:
		_face.modulate = Color(0.55, 0.55, 0.58, 0.85)
	elif dim:
		_face.modulate = Color(0.72, 0.72, 0.74, 1.0)
	else:
		_face.modulate = Color.WHITE
	tooltip_text = _tooltip() if face_up else ""
	_face.queue_redraw()


func _tooltip() -> String:
	if card.is_empty():
		return ""
	var title := Txt.card_title(str(card.get("title", card.get("def", ""))))
	var rules := Txt.card_rules(card)
	return title + ("\n" + rules if rules != "" else "")


func _sync_glow() -> void:
	if _glow_tween != null:
		_glow_tween.kill()
		_glow_tween = null
	_face.glow_color = glow
	if not is_inside_tree():
		_face.glow_strength = 1.0 if glow.a > 0.0 else 0.0
		return
	if glow.a <= 0.0:
		_face.glow_strength = 0.0
		_face.queue_redraw()
		return
	_glow_tween = create_tween().set_loops()
	_glow_tween.tween_method(_set_glow_strength, 0.35, 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	_glow_tween.tween_method(_set_glow_strength, 1.0, 0.35, 0.7).set_trans(Tween.TRANS_SINE)


func _set_glow_strength(value: float) -> void:
	_face.glow_strength = value
	_face.queue_redraw()


func _motion(seconds: float) -> float:
	var look := get_node_or_null(^"/root/Look")
	return float(look.call(&"motion", seconds)) if look != null else seconds
