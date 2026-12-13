class_name GearShifter
extends Control
## H-pattern gear gate (1 3 on top, 2 4 below) with an animated lever.
##
## Shows the current gear (ghost ring), the planned gear (lever knob), which
## targets are allowed, a Heat-cost marker on ±2 shifts and the cooldown each
## gear grants (3 / 1 / 0 / 0). Click a gate end or use ↑/↓ or 1–4 when focused.
##
## [codeblock]
## shifter.set_current(2)
## shifter.set_options(opts.plan.gears)  # [{gear, ok, cost, reason}]
## shifter.gear_selected.connect(func(g): ...)
## [/codeblock]

signal gear_selected(gear: int)

const COOLDOWN_BY_GEAR := [3, 1, 0, 0]
const _KNOB_R := 17.0

## Accept clicks and keys.
@export var interactive: bool = true:
	set(value):
		interactive = value
		focus_mode = Control.FOCUS_ALL if value else Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if value else Control.CURSOR_ARROW
		queue_redraw()

var current_gear: int = 1
var selected_gear: int = 1
## gear -> {ok, cost, reason}
var _options: Dictionary = {}
var _knob_pos: Vector2 = Vector2.ZERO
var _hover_gear: int = 0
var _tween: Tween


func _init() -> void:
	custom_minimum_size = Vector2(168, 176)
	interactive = true
	mouse_exited.connect(func() -> void:
		_hover_gear = 0
		queue_redraw())
	resized.connect(func() -> void:
		_knob_pos = _slot(selected_gear)
		queue_redraw())


## Sets the gear the car is in now (and moves the lever there).
func set_current(gear: int) -> void:
	current_gear = clampi(gear, 1, 4)
	select(current_gear, false)


## Allowed targets from engine options: [{gear, ok, cost, reason}]. Empty = all allowed, free.
func set_options(gears: Array) -> void:
	_options.clear()
	for g: Variant in gears:
		if g is Dictionary:
			_options[int(g.get("gear", 0))] = g
	queue_redraw()


## Moves the lever to [param gear] (animated through neutral). Emits nothing.
func select(gear: int, animate: bool = true) -> void:
	var from := selected_gear
	selected_gear = clampi(gear, 1, 4)
	if _tween != null:
		_tween.kill()
	if not animate or not is_inside_tree() or from == selected_gear:
		_knob_pos = _slot(selected_gear)
		queue_redraw()
		return
	_animate_path([_neutral(from), _neutral(selected_gear), _slot(selected_gear)])


## Whether [param gear] can be chosen now.
func is_allowed(gear: int) -> bool:
	if gear < 1 or gear > 4:
		return false
	if _options.is_empty():
		return absi(gear - current_gear) <= 2
	return bool((_options.get(gear, {}) as Dictionary).get("ok", false))


## Heat cost of shifting to [param gear].
func cost_of(gear: int) -> int:
	if _options.has(gear):
		return int((_options[gear] as Dictionary).get("cost", 0))
	return 1 if absi(gear - current_gear) == 2 else 0


## Moves the knob from its live position through each waypoint (via neutral).
func _animate_path(path: Array[Vector2]) -> void:
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	var start := _knob_pos
	for p: Vector2 in path:
		_tween.tween_method(_set_knob, start, p, 0.08 if p != path.back() else 0.14)
		start = p
	_sfx(&"gear_shift")


func _set_knob(p: Vector2) -> void:
	_knob_pos = p
	queue_redraw()


# --- Geometry ------------------------------------------------------------------

func _cols() -> Array[float]:
	return [size.x * 0.34, size.x * 0.74]


func _rows() -> Array[float]:
	return [32.0, size.y - 34.0]


func _slot(gear: int) -> Vector2:
	var col := 0 if gear <= 2 else 1
	var row := 0 if gear % 2 == 1 else 1
	return Vector2(_cols()[col], _rows()[row])


func _neutral(gear: int) -> Vector2:
	return Vector2(_slot(gear).x, size.y * 0.5)


func _gear_at(p: Vector2) -> int:
	for g in range(1, 5):
		if p.distance_to(_slot(g)) <= _KNOB_R + 8.0:
			return g
	return 0


# --- Input ----------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if not interactive:
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		var g := _gear_at(motion.position)
		if g != _hover_gear:
			_hover_gear = g
			queue_redraw()
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_try_pick(_gear_at(mb.position))
		accept_event()
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		var target := 0
		match key.keycode:
			KEY_UP:
				target = selected_gear + 1
			KEY_DOWN:
				target = selected_gear - 1
			KEY_1, KEY_2, KEY_3, KEY_4:
				target = key.keycode - KEY_0
		if target != 0:
			_try_pick(target)
			accept_event()


func _try_pick(gear: int) -> void:
	if gear == 0 or not is_allowed(gear):
		if gear != 0:
			_sfx(&"ui_error")
		return
	select(gear)
	gear_selected.emit(gear)


func _make_custom_tooltip(for_text: String) -> Object:
	return KitTooltip.build(for_text)


func _get_tooltip(at_position: Vector2) -> String:
	var g := _gear_at(at_position)
	if g == 0:
		return "Rapport\nClique un rapport ou utilise ↑/↓."
	var lines: PackedStringArray = ["%s rapport · %d carte%s" % [Txt.gear_name(g).capitalize(), g, "s" if g > 1 else ""]]
	if cost_of(g) > 0:
		lines.append("Saut de deux rapports : %d Chaleur." % cost_of(g))
	lines.append("Refroidissement : %d." % COOLDOWN_BY_GEAR[g - 1])
	if not is_allowed(g):
		var reason := str((_options.get(g, {}) as Dictionary).get("reason", "gear_jump_too_big"))
		lines.append(Txt.reason(reason))
	return "\n".join(lines)


func _sfx(cue: StringName) -> void:
	var sfx := get_node_or_null(^"/root/Sfx")
	if sfx != null and sfx.has_method(&"play"):
		sfx.call(&"play", cue)


# --- Drawing -------------------------------------------------------------------

func _draw() -> void:
	var plate := StyleBoxFlat.new()
	plate.bg_color = Look.SURFACE_LO
	plate.set_corner_radius_all(Look.RADIUS_L)
	plate.border_width_top = 2
	plate.border_color = Color(0, 0, 0, 0.6)
	plate.anti_aliasing = true
	draw_style_box(plate, Rect2(Vector2.ZERO, size))
	_draw_gate()
	for g in range(1, 5):
		_draw_slot(g)
	_draw_knob()


func _draw_gate() -> void:
	var w := 12.0
	var groove := Color(0, 0, 0, 0.55)
	var cols := _cols()
	var mid := size.y * 0.5
	draw_line(Vector2(cols[0], mid), Vector2(cols[1], mid), groove, w, true)
	for g in range(1, 5):
		draw_line(_neutral(g), _slot(g), groove, w, true)
	for p: Vector2 in [Vector2(cols[0], mid), Vector2(cols[1], mid)]:
		draw_circle(p, w * 0.5, groove)
	for g in range(1, 5):
		draw_circle(_slot(g), w * 0.5, groove)


func _draw_slot(g: int) -> void:
	var p := _slot(g)
	var allowed := is_allowed(g)
	var top := g % 2 == 1
	var label_y := p.y - _KNOB_R - 4.0 if top else p.y + _KNOB_R + 16.0
	var label_color := Look.TEXT if allowed or g == current_gear else Look.TEXT_FAINT
	if interactive and allowed and g != selected_gear:
		var ring_color := Look.MUSTARD if g == _hover_gear else Color(Look.MUSTARD, 0.45)
		draw_arc(p, _KNOB_R - 2.0, 0.0, TAU, 40, ring_color, 2.0, true)
	if g == current_gear and g != selected_gear:
		draw_arc(p, _KNOB_R - 2.0, 0.0, TAU, 40, Color(Look.TEXT, 0.35), 2.0, true)
		draw_string(Look.FONT_DISPLAY, Vector2(p.x - 20, p.y + 5), str(g), HORIZONTAL_ALIGNMENT_CENTER, 40, Look.FS_S, Color(Look.TEXT, 0.5))
	# Gear number beside the slot (outside the knob) on the outer side.
	var side := -1.0 if g <= 2 else 1.0
	var num_x := p.x + side * (_KNOB_R + 14.0)
	draw_string(Look.FONT_DISPLAY, Vector2(num_x - 12, p.y + 7), str(g), HORIZONTAL_ALIGNMENT_CENTER, 24, Look.FS_L, label_color)
	# Cooldown mark (snowflake + count) under/over the number.
	var cool: int = COOLDOWN_BY_GEAR[g - 1]
	var mark_y := label_y if top else label_y - 10.0
	var mark := Vector2(num_x, mark_y - (2.0 if top else -2.0))
	var cool_color := Look.COOLDOWN if cool > 0 else Color(Look.TEXT_FAINT, 0.7)
	draw_texture(Icons.tex(&"cooldown", 14, cool_color), mark + Vector2(-15, -11))
	draw_string(Look.FONT_DISPLAY, mark + Vector2(1, 0), str(cool), HORIZONTAL_ALIGNMENT_LEFT, -1, Look.FS_XS, cool_color)
	# Heat cost marker for ±2 shifts.
	var cost := cost_of(g)
	if cost > 0 and g != current_gear:
		var center := Vector2(p.x - side * (_KNOB_R + 6.0), p.y + (-_KNOB_R + 2.0 if top else _KNOB_R - 2.0))
		var pill := Rect2(center - Vector2(17, 10), Vector2(34, 20))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Look.HEAT.darkened(0.1) if allowed else Look.SURFACE_TOP
		sb.set_corner_radius_all(10)
		sb.anti_aliasing = true
		draw_style_box(sb, pill)
		draw_texture(Icons.tex(&"heat", 14, Look.TEXT), pill.position + Vector2(4, 3))
		draw_string(Look.FONT_DISPLAY, pill.position + Vector2(19, 15), str(cost), HORIZONTAL_ALIGNMENT_LEFT, -1, Look.FS_XS, Look.TEXT)


func _draw_knob() -> void:
	var p := _knob_pos
	draw_circle(p + Vector2(0, 3), _KNOB_R, Color(0, 0, 0, 0.45))
	draw_circle(p, _KNOB_R, Look.SURFACE_TOP.lightened(0.15))
	draw_circle(p + Vector2(-4, -5), _KNOB_R * 0.55, Color(1, 1, 1, 0.12))
	draw_arc(p, _KNOB_R, 0.0, TAU, 48, Look.MUSTARD, 3.0, true)
	draw_string(Look.FONT_DISPLAY, Vector2(p.x - _KNOB_R, p.y + 7.5), str(selected_gear),
		HORIZONTAL_ALIGNMENT_CENTER, _KNOB_R * 2.0, Look.FS_L, Look.TEXT)
	if has_focus():
		draw_arc(p, _KNOB_R + 5.0, 0.0, TAU, 48, Color(Look.TEXT, 0.6), 1.5, true)
