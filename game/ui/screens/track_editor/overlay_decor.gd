extends RefCounted
## Décor gizmos of the editor overlay: placement ghost (drawn with the
## board's own painters, so it previews the real look), selection frames,
## scale / resize / rotate handles and the marquee (v1 look).

const DecorEdit := preload("res://ui/screens/track_editor/decor_edit.gd")
const Rocks := preload("res://presentation/board/decor_rocks.gd")
const Bleachers := preload("res://presentation/board/decor_bleachers.gd")
const Trees := preload("res://presentation/board/decor_trees.gd")

const FRAME := Color(0.95, 0.85, 0.2, 0.95)
const MARQUEE_FILL := Color(0.5, 0.78, 1.0, 0.12)
const MARQUEE_EDGE := Color(0.5, 0.78, 1.0, 0.85)
## Opacity of the placement ghost (its CanvasGroup: overlaps never stack).
const GHOST_ALPHA := 0.6


static func draw(canvas: CanvasItem, ed: TrackEditorDoc, st: TrackEditorState, z: float) -> void:
	if st.is_placing() and st.ghost_on:
		var ghost := DecorEdit.make_item(st.brush, st.ghost_pos, st.place_seed(st.brush))
		canvas.draw_arc(ghost.position, DecorEdit.shape_radius(ghost) * DecorEdit.HIT_PAD, 0.0, TAU, 40,
				Color(FRAME, 0.8), 1.5 / z, true)
	if st.marquee_on:
		canvas.draw_rect(st.marquee, MARQUEE_FILL, true)
		canvas.draw_rect(st.marquee, MARQUEE_EDGE, false, 1.5 / z, true)
	var items := ed.doc.decorations
	var sel: Array[int] = []
	for i in st.decor:
		if i >= 0 and i < items.size():
			sel.append(i)
	if sel.is_empty():
		return
	for i in sel:
		_loop(canvas, DecorEdit.corners(items[i]), 2.0 / z)
	var h := 5.0 / z
	if sel.size() == 1:
		var item := items[sel[0]]
		var corners := DecorEdit.corners(item)
		for p in corners:
			_square(canvas, p, h)
		if DecorEdit.uses_free_size(item):
			for p in DecorEdit.edge_mids(item):
				_square(canvas, p, h * 0.85)
		_rotate_handle(canvas, corners[0].lerp(corners[1], 0.5), DecorEdit.rotate_handle(item), z)
		return
	var rect := DecorEdit.group_rect(items, sel)
	var box := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	_loop(canvas, box, 2.0 / z)
	for p in box:
		_square(canvas, p, h)
	_rotate_handle(canvas, box[0].lerp(box[1], 0.5), DecorEdit.group_rotate_handle(rect), z)


## The placement ghost, opaque (the overlay draws it in a translucent
## CanvasGroup).
static func draw_placing(canvas: CanvasItem, ed: TrackEditorDoc, st: TrackEditorState) -> void:
	if st.mode != TrackEditorState.Mode.DECOR or not st.is_placing() or not st.ghost_on:
		return
	var item := DecorEdit.make_item(st.brush, st.ghost_pos, st.place_seed(st.brush))
	var front := Bleachers.front_sign(item, st.model) if st.model != null else 1.0
	draw_item(canvas, item, ed.doc.style, ed.doc.ground_theme, front)


## An item as the board draws it (placement ghost, palette swatches).
static func draw_item(canvas: CanvasItem, item: TrackDecor.Item, style: TrackStyle, ground_theme: String,
		front: float = 1.0) -> void:
	match item.type:
		TrackDecor.ROCK:
			Rocks.draw(canvas, item, Rocks.base_color(ground_theme))
		TrackDecor.BLEACHERS:
			Bleachers.draw(canvas, item, style, front)
		_:
			Trees.draw_preview(canvas, item, style)


static func _loop(canvas: CanvasItem, pts: PackedVector2Array, width: float) -> void:
	var closed := pts.duplicate()
	closed.append(pts[0])
	canvas.draw_polyline(closed, FRAME, width, true)


static func _square(canvas: CanvasItem, p: Vector2, h: float) -> void:
	canvas.draw_rect(Rect2(p - Vector2(h, h), Vector2(h, h) * 2.0), FRAME, true)


static func _rotate_handle(canvas: CanvasItem, from: Vector2, at: Vector2, z: float) -> void:
	canvas.draw_line(from, at, FRAME, 2.0 / z, true)
	canvas.draw_circle(at, 6.0 / z, FRAME, true, -1.0, true)
	canvas.draw_arc(at, 3.6 / z, -PI * 0.75, PI * 0.75, 16, Look.INK, 1.5 / z, true)
