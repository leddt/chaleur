extends Control
## Small top-down road diagrams for "Comment jouer": a straight strip of
## spaces (2 lanes) with real car sprites, a ghost target and arrows.
## Kinds: "slipstream" (+2 behind a car), "corner" (line + limit sign),
## "move" (reveal: advance by the speed), "blocked" (full space → stop behind).

const SPACES := 8
const ROAD := Color("3a3b3f")
const ROAD_EDGE := Color("26272b")
const LINE := Color(1, 1, 1, 0.16)

var kind := "slipstream"
var _cars: Array[Node2D] = []


func _init() -> void:
	custom_minimum_size = Vector2(400, 214)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	resized.connect(_layout)
	match kind:
		"slipstream":
			_car(1, 2, 0.0, 1.0)
			_car(0, 1, 1.0, 1.0)
			_car(0, 3, 1.0, 0.35)
		"corner":
			_car(0, 0, 0.0, 1.0)
			_car(0, 6, 0.0, 0.35)
		"move":
			_car(2, 0, 0.0, 1.0)
			_car(2, 5, 0.0, 0.35)
		"blocked":
			_car(1, 5, 0.0, 1.0)
			_car(3, 5, 1.0, 1.0)
			_car(0, 1, 0.0, 1.0)
			_car(0, 4, 0.0, 0.35)
	_layout()


func _car(color_index: int, space: int, lane: float, alpha: float) -> void:
	var sprite := CarSprite.new()
	sprite.body_color = Palette.player_color(color_index)
	sprite.modulate.a = alpha
	sprite.set_meta(&"slot", Vector2(space, lane))
	add_child(sprite)
	_cars.append(sprite)


func _space_w() -> float:
	return (size.x - 20.0) / SPACES


func _road_rect() -> Rect2:
	return Rect2(10.0, size.y * 0.42 - 40.0, size.x - 20.0, 80.0)


func _slot_pos(space: float, lane: float) -> Vector2:
	var r := _road_rect()
	return Vector2(r.position.x + (space + 0.5) * _space_w(), r.position.y + 20.0 + lane * 40.0)


func _layout() -> void:
	var scale_f := clampf(_space_w() * 0.8 / 34.0, 0.7, 1.6)
	for c in _cars:
		var slot: Vector2 = c.get_meta(&"slot")
		c.position = _slot_pos(slot.x, slot.y)
		c.scale = Vector2.ONE * scale_f
	queue_redraw()


func _draw() -> void:
	var r := _road_rect()
	draw_rect(r.grow(4.0), ROAD_EDGE)
	draw_rect(r, ROAD)
	var w := _space_w()
	for i in range(1, SPACES):
		var x := r.position.x + i * w
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), LINE, 2.0)
	_dashed(Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y))
	_kerb(Rect2(r.position.x, r.position.y - 10.0, r.size.x, 6.0))
	_kerb(Rect2(r.position.x, r.end.y + 4.0, r.size.x, 6.0))
	match kind:
		"slipstream":
			_arrow(_slot_pos(1.0, 1.0), _slot_pos(3.0, 1.0), Look.SLIPSTREAM, "+2")
		"corner":
			_corner_line(4.0, 3)
			_arrow(_slot_pos(0.0, 0.0), _slot_pos(6.0, 0.0), Look.HEAT, "6")
		"move":
			_arrow(_slot_pos(0.0, 0.0), _slot_pos(5.0, 0.0), Look.MUSTARD, "5")
		"blocked":
			_arrow(_slot_pos(1.0, 0.0), _slot_pos(4.0, 0.0), Look.DANGER, "")
			_cross(_slot_pos(5.0, 0.5) + Vector2(0, -58))


func _dashed(a: Vector2, b: Vector2) -> void:
	var x := a.x
	while x < b.x:
		draw_line(Vector2(x, a.y), Vector2(minf(x + 10.0, b.x), a.y), Color(1, 1, 1, 0.35), 2.0)
		x += 20.0


func _kerb(rect: Rect2) -> void:
	var x := rect.position.x
	var i := 0
	while x < rect.end.x:
		var c := Look.RACE_RED if i % 2 == 0 else Look.KERB_WHITE
		draw_rect(Rect2(x, rect.position.y, minf(12.0, rect.end.x - x), rect.size.y), c)
		x += 12.0
		i += 1


func _corner_line(after_space: float, limit: int) -> void:
	var r := _road_rect()
	var x := r.position.x + after_space * _space_w()
	draw_line(Vector2(x, r.position.y - 12.0), Vector2(x, r.end.y + 12.0), Look.SUCCESS, 4.0)
	var c := Vector2(x, r.position.y - 36.0)
	draw_circle(c, 20.0, Look.KERB_WHITE)
	draw_arc(c, 20.0, 0.0, TAU, 40, Look.RACE_RED, 5.0, true)
	var font := Look.FONT_DISPLAY
	var s := str(limit)
	var ts := font.get_string_size(s, HORIZONTAL_ALIGNMENT_CENTER, -1, 22)
	draw_string(font, c + Vector2(-ts.x * 0.5, 8.0), s, HORIZONTAL_ALIGNMENT_CENTER, -1, 22, Look.INK)


func _arrow(a: Vector2, b: Vector2, color: Color, text: String) -> void:
	var y := _road_rect().end.y + 30.0
	var p0 := Vector2(a.x, y)
	var p1 := Vector2(b.x, y)
	draw_line(p0, p1, color, 4.0, true)
	draw_colored_polygon(PackedVector2Array([p1 + Vector2(4, 0), p1 + Vector2(-10, -8), p1 + Vector2(-10, 8)]), color)
	draw_circle(p0, 5.0, color)
	if text != "":
		var font := Look.FONT_DISPLAY
		var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 20)
		var mid := (p0 + p1) * 0.5
		var box := Rect2(mid.x - ts.x * 0.5 - 8.0, y + 6.0, ts.x + 16.0, 26.0)
		draw_style_box(_pill(color), box)
		draw_string(font, Vector2(box.position.x + 8.0, box.position.y + 20.0), text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Palette.text_on(color))


func _cross(c: Vector2) -> void:
	draw_circle(c, 14.0, Look.DANGER)
	draw_line(c + Vector2(-6, -6), c + Vector2(6, 6), Look.TEXT, 3.0)
	draw_line(c + Vector2(6, -6), c + Vector2(-6, 6), Look.TEXT, 3.0)


func _pill(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(Look.RADIUS_M)
	return sb
