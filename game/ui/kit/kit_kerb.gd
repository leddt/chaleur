class_name KitKerb
extends Control
## The signature kerb stripe (slanted red/white blocks), drawn in code.
## Set [member scroll_speed] > 0 to make it scroll (pixels per second).

## First stripe colour.
@export var color_a: Color = Look.RACE_RED
## Second stripe colour.
@export var color_b: Color = Look.KERB_WHITE
## Width of one stripe in pixels.
@export var stripe_width: float = 14.0
## Horizontal slant of each stripe in pixels.
@export var slant: float = 8.0
## Scroll speed in pixels per second (0 = static).
@export var scroll_speed: float = 0.0:
	set(value):
		scroll_speed = value
		set_process(value != 0.0)

var _offset: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_process(scroll_speed != 0.0)


func _process(delta: float) -> void:
	_offset = fposmod(_offset + scroll_speed * delta, stripe_width * 2.0)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), color_b)
	var h := size.y
	var x := -stripe_width * 2.0 - slant + _offset
	while x < size.x + slant:
		var pts := PackedVector2Array([
			Vector2(x + slant, 0), Vector2(x + slant + stripe_width, 0),
			Vector2(x + stripe_width, h), Vector2(x, h)])
		draw_colored_polygon(pts, color_a)
		x += stripe_width * 2.0
