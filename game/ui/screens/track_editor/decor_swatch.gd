extends Control
## Palette tile picture: the next item of a décor brush (its real seeded
## shape) or a selection-arrow icon, fitted in the tile.

const OverlayDecor := preload("res://ui/screens/track_editor/overlay_decor.gd")
const DecorEdit := preload("res://ui/screens/track_editor/decor_edit.gd")

var brush := ""
var item_seed := 1
var style: TrackStyle = TrackStyle.new()
var ground_theme := TrackGround.DEFAULT_THEME


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func show_brush(p_brush: String, p_seed: int, p_style: TrackStyle, p_ground: String) -> void:
	brush = p_brush
	item_seed = p_seed
	style = p_style
	ground_theme = p_ground
	queue_redraw()


func _draw() -> void:
	var box := Rect2(Vector2(8, 6), size - Vector2(16, 26))
	if not brush in TrackDecor.TYPES:
		_draw_cursor(box.get_center() + Vector2(-7, -11))
		return
	var item := DecorEdit.make_item(brush, Vector2.ZERO, item_seed)
	var r := maxf(DecorEdit.shape_radius(item), 1.0)
	var fit := minf(box.size.x, box.size.y) * 0.5 / r
	draw_set_transform(box.get_center(), 0.0, Vector2(fit, fit))
	OverlayDecor.draw_item(self, item, style, ground_theme)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Selection arrow (mouse pointer).
func _draw_cursor(at: Vector2) -> void:
	var pts := PackedVector2Array([Vector2(0, 0), Vector2(0, 21), Vector2(5, 16), Vector2(9, 24),
			Vector2(12, 23), Vector2(8, 15), Vector2(15, 15)])
	for i in pts.size():
		pts[i] += at
	draw_colored_polygon(pts, Look.TEXT)
	var loop := pts.duplicate()
	loop.append(pts[0])
	draw_polyline(loop, Look.INK, 1.5, true)
