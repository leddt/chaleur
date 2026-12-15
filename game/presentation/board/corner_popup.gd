extends Node2D

## Floating caption next to a corner badge ("Limite 3 · Vitesse 6 → −3
## Chaleur"). Drawn in screen pixels (BoardView counter-scales it); pops in,
## holds, fades out and frees itself.

const HEIGHT := 34.0
const PAD := 12.0
const FONT_SIZE := 18
const STRIPE := 5.0
const RISE := 30.0

var text: String = ""
var accent: Color = BoardStyle.OK_COLOR
var _box := StyleBoxFlat.new()
var _pop := 0.0
## Layout inside the free view area (screen px): flipped below the badge
## near the top edge, shifted sideways near the side edges.
var _below := false
var _shift := 0.0
var _clearance := 18.0


func _ready() -> void:
	_box.bg_color = Color(BoardStyle.INK, 0.94)
	_box.set_corner_radius_all(7)
	_box.border_color = accent
	_box.border_width_left = int(STRIPE)
	_box.shadow_color = Color(0, 0, 0, 0.35)
	_box.shadow_size = 6
	_box.shadow_offset = Vector2(0, 3)


## Pop in (awaited), then hold `hold` seconds, fade out and free (not awaited).
func play(hold: float, time_scale: float) -> void:
	modulate.a = 0.0
	var tw := create_tween()
	var t_in := 0.25 * time_scale
	tw.tween_property(self, "modulate:a", 1.0, t_in)
	tw.parallel().tween_method(_set_pop, 0.0, 1.0, t_in).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold * time_scale)
	tw.tween_property(self, "modulate:a", 0.0, 0.4 * time_scale)
	tw.tween_callback(queue_free)
	await get_tree().create_timer(t_in).timeout


## Keeps the caption inside `area` (screen px) given its anchor on screen.
## `badge_px`: on-screen badge scale, to clear the sign.
func fit_inside(anchor: Vector2, area: Rect2, badge_px: float) -> void:
	_clearance = 18.0 * badge_px
	var half := _width() * 0.5
	_below = anchor.y - _clearance - RISE - HEIGHT < area.position.y
	_shift = clampf(anchor.x, area.position.x + half + 6.0, area.end.x - half - 6.0) - anchor.x
	queue_redraw()


func _width() -> float:
	return BoardStyle.body_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + PAD * 2.0 + STRIPE


func _set_pop(v: float) -> void:
	_pop = v
	queue_redraw()



func _draw() -> void:
	var font := BoardStyle.body_font()
	var width := _width()
	var s := lerpf(0.7, 1.0, _pop)
	var dir := 1.0 if _below else -1.0
	draw_set_transform(Vector2(0.0, dir * (_clearance + (RISE - 18.0) * _pop)), 0.0, Vector2(s, s))
	var top := 0.0 if _below else -HEIGHT
	var rect := Rect2(_shift - width * 0.5, top, width, HEIGHT)
	draw_style_box(_box, rect)
	var tip := PackedVector2Array([Vector2(-7, 0), Vector2(7, 0), Vector2(0, -8 * dir)])
	draw_colored_polygon(tip, _box.bg_color)
	var baseline := top + HEIGHT * 0.5 + (font.get_ascent(FONT_SIZE) - font.get_descent(FONT_SIZE)) * 0.5
	draw_string(font, Vector2(rect.position.x + PAD + STRIPE, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, BoardStyle.PAPER)
	draw_set_transform(Vector2.ZERO)
