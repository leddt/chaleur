extends Node2D
## Editing gizmos drawn above the board, in world units (EditorBoard.add_overlay):
## live centerline during drags, control points and handles, space / sector
## highlights and numbers, the dragged corner sign, and the décor gizmos
## (overlay_decor.gd). Stroke widths and labels keep a constant screen size.

const OverlayDecor := preload("res://ui/screens/track_editor/overlay_decor.gd")
const PaintCanvas := preload("res://presentation/board/paint_canvas.gd")
const SpaceEdit := preload("res://ui/screens/track_editor/space_edit.gd")
const SplineEdit := preload("res://ui/screens/track_editor/spline_edit.gd")

const SPACE_FILL := Color(1.0, 0.85, 0.2, 0.32)
const SECTOR_FILL := Color(0.44, 0.66, 1.0, 0.26)
const HANDLE_OUT := Color(0.35, 0.75, 1.0, 0.95)
const HANDLE_IN := Color(0.75, 0.45, 1.0, 0.95)
const NUMBER_PX := 13

var ed: TrackEditorDoc
var st: TrackEditorState
var tools: RefCounted ## editor_tools.gd
var board: EditorBoard
## Placement ghost: the real item look, translucent as one picture, below
## the gizmos.
var _ghost := CanvasGroup.new()
var _ghost_item: Node2D = PaintCanvas.new(_paint_ghost, "Item")


func setup(p_ed: TrackEditorDoc, p_st: TrackEditorState, p_tools: RefCounted, p_board: EditorBoard) -> void:
	ed = p_ed
	st = p_st
	tools = p_tools
	board = p_board
	z_index = 10
	_ghost.name = "Ghost"
	_ghost.self_modulate.a = OverlayDecor.GHOST_ALPHA
	_ghost.show_behind_parent = true
	_ghost.add_child(_ghost_item)
	add_child(_ghost)


func _paint_ghost(canvas: CanvasItem) -> void:
	if st != null and ed != null:
		OverlayDecor.draw_placing(canvas, ed, st)


func _draw() -> void:
	if st == null or ed == null:
		return
	_ghost_item.queue_redraw()
	var z := maxf(board.world_to_px(1.0), 0.0001)
	if st.live_baked.size() > 1:
		var line := st.live_baked.duplicate()
		line.append(line[0])
		draw_polyline(line, Color(Look.MUSTARD, 0.9), 2.5 / z, true)
	match st.mode:
		TrackEditorState.Mode.TRACE:
			_draw_points(z)
		TrackEditorState.Mode.SPACES:
			_draw_spaces(z, false)
		TrackEditorState.Mode.SECTORS:
			_draw_spaces(z, true)
		TrackEditorState.Mode.DECOR:
			OverlayDecor.draw(self, ed, st, z)


func _draw_points(z: float) -> void:
	var spline := ed.doc.spline
	var font := Look.FONT_BODY
	for i in spline.point_count():
		var cp := spline.get_point(i)
		var selected := i == st.point
		if selected and cp.type != TrackSpline.PointType.AUTO_SMOOTH:
			var out_h := SplineEdit.out_handle_world(spline, i)
			var in_h := SplineEdit.in_handle_world(spline, i)
			var in_col := HANDLE_IN if cp.type == TrackSpline.PointType.FREE else HANDLE_OUT
			draw_line(cp.position, out_h, HANDLE_OUT, 1.6 / z, true)
			draw_line(cp.position, in_h, in_col, 1.6 / z, true)
			draw_circle(out_h, 6.0 / z, HANDLE_OUT, true, -1.0, true)
			draw_circle(in_h, (6.0 if cp.type == TrackSpline.PointType.FREE else 4.0) / z, in_col, true, -1.0, true)
		var r := (10.0 if selected else 8.0) / z
		draw_circle(cp.position, r, point_color(cp.type, selected), true, -1.0, true)
		draw_arc(cp.position, r, 0.0, TAU, 24, Color.WHITE if selected else Color(0, 0, 0, 0.75), 2.0 / z, true)
		_label(font, cp.position + Vector2(12.0, -8.0) / z, "%d %s" % [i + 1, Txt.Editor.POINT_TYPE_LETTERS[cp.type]], z)


func _draw_spaces(z: float, sectors: bool) -> void:
	var model := st.model
	if model == null:
		return
	var seg := model.segmentation
	var n := model.space_count()
	if sectors and st.sector >= 0:
		var list := SpaceEdit.sectors(ed.doc, n)
		if st.sector < list.size():
			var s := int(list[st.sector]["from"])
			for _k in SpaceEdit.sector_length(list[st.sector], n):
				_fill_space(seg, s, SECTOR_FILL)
				s = posmod(s + 1, n)
	elif not sectors and st.space >= 0 and st.space < n:
		_fill_space(seg, st.space, SPACE_FILL)
	if st.show_numbers:
		var font := Look.FONT_BODY
		for g in n:
			var c := model.space_center(model.geom_to_play(g))
			_label(font, c, str(SpaceEdit.display_number(ed.doc, n, g)), z, true)
	if tools != null and tools.spaces.dragging_badge():
		var p: Vector2 = tools.spaces.drag_badge_world
		draw_arc(p, board.badge_screen_radius() / z, 0.0, TAU, 32, Look.MUSTARD, 3.0 / z, true)


func _fill_space(seg: TrackSegmentation, space: int, color: Color) -> void:
	for q in SpaceEdit.space_quads(seg, space):
		for tri: Array in [[0, 1, 2], [0, 2, 3]]:
			var a: Vector2 = q[tri[0]]
			var b: Vector2 = q[tri[1]]
			var c: Vector2 = q[tri[2]]
			if absf((b - a).cross(c - a)) > 0.05:
				draw_colored_polygon(PackedVector2Array([a, b, c]), color)


## Text at a constant screen size; [param centered] around [param at].
func _label(font: Font, at: Vector2, text: String, z: float, centered: bool = false) -> void:
	draw_set_transform(at, 0.0, Vector2.ONE / z)
	var offset := Vector2.ZERO
	if centered:
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, NUMBER_PX).x
		offset = Vector2(-w * 0.5, NUMBER_PX * 0.35)
	draw_string_outline(font, offset, text, HORIZONTAL_ALIGNMENT_LEFT, -1, NUMBER_PX, 4, Color(0, 0, 0, 0.8))
	draw_string(font, offset, text, HORIZONTAL_ALIGNMENT_LEFT, -1, NUMBER_PX, Look.TEXT)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Control point colour by type (Auto blue-grey, Tension white, Libre orange).
static func point_color(t: TrackSpline.PointType, selected: bool) -> Color:
	match t:
		TrackSpline.PointType.AUTO_SMOOTH:
			return Color(0.45, 0.7, 0.95) if selected else Color(0.55, 0.65, 0.75)
		TrackSpline.PointType.FREE:
			return Color(0.95, 0.55, 0.25) if selected else Color(0.85, 0.7, 0.45)
		_:
			return Color(1.0, 0.35, 0.3) if selected else Color(0.9, 0.9, 0.95)
