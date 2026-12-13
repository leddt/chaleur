extends Node2D

## Speed-limit sign of one corner (drawn in screen pixels; BoardView keeps it
## at a readable size whatever the zoom). A small dark chip shows the corner
## number; a faint leader points at the corner line.

const RADIUS := 16.0
const RING_WIDTH := 4.0
const CHIP_RADIUS := 7.0
const CHIP_OFFSET := Vector2(-13.0, -12.0)

var limit: int = 0
var number: int = 0
## World position of the corner line centre (leader target).
var line_center: Vector2 = Vector2.ZERO
## Road edge on the badge side, the outward direction and the authored nudge:
## the badge sits just off the road whatever its on-screen size.
var edge: Vector2 = Vector2.ZERO
var outward: Vector2 = Vector2.UP
var nudge: Vector2 = Vector2.ZERO


## Rescales to `screen_scale` / `zoom` and moves the badge clear of the road.
func set_view_scale(world_scale: float) -> void:
	if is_equal_approx(scale.x, world_scale):
		return
	scale = Vector2(world_scale, world_scale)
	position = edge + outward * (RADIUS + 5.0) * world_scale + nudge
	queue_redraw()
var _flash := 0.0
var _flash_color := BoardStyle.BADGE_RING


## Short pulse, tinted with a feedback colour.
func flash(color: Color) -> void:
	_flash_color = color
	var tw := create_tween()
	tw.tween_method(_set_flash, 1.0, 0.0, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _set_flash(v: float) -> void:
	_flash = v
	queue_redraw()


func _draw() -> void:
	var leader := (line_center - position) / maxf(scale.x, 0.0001)
	if leader.length() > RADIUS + 4.0:
		draw_line(leader.normalized() * (RADIUS + 1.0), leader, Color(1, 1, 1, 0.45), 1.5, true)
		draw_circle(leader, 2.2, Color(1, 1, 1, 0.6), true, -1.0, true)
	var grow := 1.0 + _flash * 0.22
	var r := RADIUS * grow
	if _flash > 0.0:
		var halo := _flash_color
		halo.a = 0.45 * _flash
		draw_circle(Vector2.ZERO, r + 9.0 * _flash, halo, true, -1.0, true)
	draw_circle(Vector2(1.5, 2.5), r + 1.0, BoardStyle.SHADOW, true, -1.0, true)
	draw_circle(Vector2.ZERO, r + 1.0, BoardStyle.INK, true, -1.0, true)
	draw_circle(Vector2.ZERO, r, BoardStyle.PAPER, true, -1.0, true)
	var ring := BoardStyle.BADGE_RING.lerp(_flash_color, _flash)
	draw_arc(Vector2.ZERO, r - 1.0 - RING_WIDTH * 0.5, 0.0, TAU, 40, ring, RING_WIDTH, true)
	BoardStyle.draw_centered_text(self, BoardStyle.display_font(), Vector2(0, -0.5), str(limit), int(17.0 * grow), BoardStyle.INK)
	var chip := CHIP_OFFSET * grow
	draw_circle(chip, CHIP_RADIUS + 1.2, BoardStyle.PAPER, true, -1.0, true)
	draw_circle(chip, CHIP_RADIUS, BoardStyle.INK, true, -1.0, true)
	BoardStyle.draw_centered_text(self, BoardStyle.display_font(), chip + Vector2(0, -0.3), str(number), 9, BoardStyle.PAPER)
