extends Control
## One step of the [StepTracker]: numbered badge + name, drawn in code.
## Status: "pending", "active", "done", "skipped".

const BADGE := 22.0
const GAP := 6.0

var number: int = 1
var label: String = ""
var status: String = "pending":
	set(value):
		status = value
		update_minimum_size()
		queue_redraw()
var accent: Color = Look.MUSTARD:
	set(value):
		accent = value
		queue_redraw()
var compact: bool = false:
	set(value):
		compact = value
		update_minimum_size()
		queue_redraw()
var pulse: float = 0.0:
	set(value):
		pulse = value
		queue_redraw()


func _get_minimum_size() -> Vector2:
	if _label_hidden():
		return Vector2(BADGE + 4.0, 30.0)
	var w := Look.FONT_BODY.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.FS_S).x
	return Vector2(BADGE + GAP + w + 4.0, 30.0)


func _label_hidden() -> bool:
	return compact and status != "active"


func _draw() -> void:
	var cy := size.y * 0.5
	var c := Vector2(2.0 + BADGE * 0.5, cy)
	var r := BADGE * 0.5
	match status:
		"active":
			draw_circle(c, r + 3.0 + 3.0 * pulse, Color(accent, 0.22 * (1.0 - pulse) + 0.08))
			draw_circle(c, r, accent)
			_draw_number(c, Palette.text_on(accent))
		"done":
			draw_circle(c, r, Look.SURFACE_TOP)
			var px := 14
			draw_texture(Icons.tex(&"check", px, Look.SUCCESS), c - Vector2(px, px) * 0.5)
		"skipped":
			draw_arc(c, r - 1.0, 0.0, TAU, 32, Look.LINE, 1.5, true)
			draw_line(c + Vector2(-5, 0), c + Vector2(5, 0), Look.TEXT_FAINT, 2.0, true)
		_:
			draw_arc(c, r - 1.0, 0.0, TAU, 32, Look.LINE, 1.5, true)
			_draw_number(c, Look.TEXT_MUTED)
	if _label_hidden():
		return
	var color := Look.TEXT_MUTED
	match status:
		"active":
			color = Look.TEXT
		"skipped":
			color = Look.TEXT_FAINT
		"done":
			color = Look.TEXT_MUTED
	var font := Look.FONT_BODY
	var x := 2.0 + BADGE + GAP
	draw_string(font, Vector2(x, cy + Look.FS_S * 0.34), label, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.FS_S, color)
	if status == "skipped":
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.FS_S).x
		draw_line(Vector2(x, cy + 1.0), Vector2(x + w, cy + 1.0), Color(Look.TEXT_FAINT, 0.8), 1.0)


func _draw_number(c: Vector2, color: Color) -> void:
	var fs := Look.FS_XS
	draw_string(Look.FONT_DISPLAY, Vector2(c.x - BADGE * 0.5, c.y + fs * 0.36), str(number),
		HORIZONTAL_ALIGNMENT_CENTER, BADGE, fs, color)


func _make_custom_tooltip(for_text: String) -> Object:
	return KitTooltip.build(for_text)
