extends RefCounted

## Small drawn parts of a car token: number plate, shadow, highlight ring and
## slipstream draft streaks. Each is a Node2D owned by CarToken.


## Upright white roundel with the seat number (never rotates with the car).
class Plate:
	extends Node2D

	const RADIUS := 4.6
	var number: int = 1

	func _draw() -> void:
		draw_circle(Vector2(0.4, 0.6), RADIUS + 0.4, Color(0, 0, 0, 0.35), true, -1.0, true)
		draw_circle(Vector2.ZERO, RADIUS + 0.6, BoardStyle.INK, true, -1.0, true)
		draw_circle(Vector2.ZERO, RADIUS, BoardStyle.PAPER, true, -1.0, true)
		BoardStyle.draw_centered_text(self, BoardStyle.display_font(), Vector2(0.0, -0.2), str(number), 7, BoardStyle.INK)


## Soft blurred silhouette; offset in screen-fixed light direction.
class Shadow:
	extends Node2D

	const OFFSET := Vector2(2.6, 4.2)
	var heading: float = 0.0:
		set(value):
			heading = value
			queue_redraw()

	func _draw() -> void:
		draw_set_transform(OFFSET, heading, Vector2.ONE)
		var r := CarSprite.footprint_rect()
		for k in 4:
			var grow := 2.4 - float(k) * 0.8
			draw_rect(r.grow(grow), Color(0, 0, 0, 0.09))
		draw_set_transform(Vector2.ZERO)


## Pulsing ring in the player colour around the active car.
class Ring:
	extends Node2D

	const RADIUS := 21.0
	var color: Color = Color.WHITE
	var _t := 0.0

	func _ready() -> void:
		set_process(is_visible_in_tree())

	func _notification(what: int) -> void:
		if what == NOTIFICATION_VISIBILITY_CHANGED:
			set_process(is_visible_in_tree())

	func _process(delta: float) -> void:
		_t = fmod(_t + delta, 1.4)
		queue_redraw()

	func _draw() -> void:
		var glow := color
		glow.a = 0.22
		draw_circle(Vector2.ZERO, RADIUS, glow, true, -1.0, true)
		draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 48, color, 2.0, true)
		for k in 2:
			var u := fmod(_t / 1.4 + float(k) * 0.5, 1.0)
			var wave := color
			wave.a = (1.0 - u) * 0.8
			draw_arc(Vector2.ZERO, RADIUS + u * 14.0, 0.0, TAU, 48, wave, 2.4 * (1.0 - u) + 0.6, true)


## Wind streaks trailing the car while it slipstreams (drawn in car space).
class Draft:
	extends Node2D

	const LANES: Array[float] = [-10.0, -6.0, -2.0, 2.0, 6.0, 10.0]
	var strength: float = 0.0:
		set(value):
			strength = value
			visible = value > 0.01
	var _t := 0.0

	func _ready() -> void:
		set_process(is_visible_in_tree())

	func _notification(what: int) -> void:
		if what == NOTIFICATION_VISIBILITY_CHANGED:
			set_process(is_visible_in_tree())

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		for i in LANES.size():
			var phase := fmod(_t * 2.2 + float(i) * 0.37, 1.0)
			var x0 := -18.0 - phase * 26.0
			var length := 14.0 + 8.0 * sin(float(i) * 1.7)
			var a := strength * (1.0 - phase) * 0.95
			draw_line(Vector2(x0, LANES[i]), Vector2(x0 - length, LANES[i]), Color(0.92, 0.97, 1.0, a), 2.2, true)
