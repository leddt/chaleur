class_name CarSprite
extends Node2D

## Procedural top-down 1960s open-wheel race car, nose toward +X, centred on
## the origin, about BoardStyle.CAR_LENGTH long. The body is tinted with the
## player colour; wheels, cockpit, helmet and wings' trim stay untinted.

const TYRE := Color("1d1e22")
const TYRE_HIGHLIGHT := Color("3a3c42")
const COCKPIT := Color("121316")
const HELMET := Color("f2efe6")
const VISOR := Color("22303c")
const ARM := Color("2a2b30")

## Body half-width profile from nose to tail: (x, half width).
const PROFILE: Array[Vector2] = [
	Vector2(17.0, 0.0), Vector2(16.6, 1.2), Vector2(15.4, 2.0), Vector2(12.0, 2.6),
	Vector2(7.0, 3.1), Vector2(3.0, 3.9), Vector2(-2.0, 4.6), Vector2(-8.0, 4.4),
	Vector2(-12.0, 3.4), Vector2(-14.5, 2.3), Vector2(-15.2, 0.0),
]

var body_color: Color = Color.WHITE:
	set(value):
		body_color = value
		queue_redraw()


## Closed body outline (local units).
static func body_polygon() -> PackedVector2Array:
	var pts := PackedVector2Array()
	for p in PROFILE:
		pts.append(Vector2(p.x, -p.y))
	for i in range(PROFILE.size() - 2, 0, -1):
		pts.append(PROFILE[i])
	return pts


## Overall footprint used for shadows / ghosts (body + wheels + wings).
static func footprint_rect() -> Rect2:
	return Rect2(-BoardStyle.CAR_LENGTH * 0.5, -BoardStyle.CAR_WIDTH * 0.5, BoardStyle.CAR_LENGTH, BoardStyle.CAR_WIDTH)


func _draw() -> void:
	# Dark bodies get a light rim so they stay visible on asphalt.
	var dark := body_color.darkened(0.45) if body_color.get_luminance() > 0.2 else body_color.lightened(0.45)
	var light := body_color.lightened(0.3)
	# Suspension arms under everything.
	for w: Vector2 in [Vector2(9.5, 5.6), Vector2(-10.0, 5.4)]:
		draw_line(Vector2(w.x - 1.5, -2.6), Vector2(w.x, -w.y), ARM, 1.0, true)
		draw_line(Vector2(w.x - 1.5, 2.6), Vector2(w.x, w.y), ARM, 1.0, true)
	_wheel(Vector2(9.5, -5.6), Vector2(3.9, 2.3))
	_wheel(Vector2(9.5, 5.6), Vector2(3.9, 2.3))
	_wheel(Vector2(-10.0, -5.4), Vector2(4.7, 2.7))
	_wheel(Vector2(-10.0, 5.4), Vector2(4.7, 2.7))
	# Wings.
	_box(Rect2(13.2, -6.4, 2.2, 12.8), dark)
	_box(Rect2(13.5, -6.0, 1.4, 12.0), body_color)
	_box(Rect2(-17.2, -7.2, 3.0, 14.4), dark)
	_box(Rect2(-16.8, -6.8, 2.2, 13.6), body_color.darkened(0.12))
	# Body with outline and a highlight stripe on the spine.
	var body := body_polygon()
	draw_colored_polygon(body, body_color)
	var outline := body.duplicate()
	outline.append(body[0])
	draw_polyline(outline, dark, 0.8, true)
	draw_line(Vector2(15.0, -0.4), Vector2(-13.0, -0.4), light, 1.3, true)
	draw_line(Vector2(-3.0, -3.4), Vector2(-9.0, -3.2), Color(1, 1, 1, 0.22), 0.9, true)
	# Cockpit and helmet.
	draw_set_transform(Vector2(3.2, 0.0), 0.0, Vector2(1.45, 1.0))
	draw_circle(Vector2.ZERO, 2.5, COCKPIT, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	draw_circle(Vector2(2.4, 0.0), 2.05, HELMET, true, -1.0, true)
	draw_arc(Vector2(2.4, 0.0), 1.55, -0.9, 0.9, 8, VISOR, 1.0, true)
	# Exhaust tips.
	draw_circle(Vector2(-15.6, -1.6), 0.7, TYRE_HIGHLIGHT, true, -1.0, true)
	draw_circle(Vector2(-15.6, 1.6), 0.7, TYRE_HIGHLIGHT, true, -1.0, true)


func _wheel(center: Vector2, half: Vector2) -> void:
	_box(Rect2(center - half, half * 2.0), TYRE)
	_box(Rect2(center.x - half.x * 0.8, center.y - half.y * 0.35, half.x * 1.6, half.y * 0.7), TYRE_HIGHLIGHT)


## Filled rectangle with an antialiased edge.
func _box(rect: Rect2, color: Color) -> void:
	draw_rect(rect, color)
	draw_rect(rect, color, false, 0.5, true)
