extends RefCounted
## Décor tool (v1 behaviour): place trees / rocks / bleachers with a ghost
## preview; select (click, Shift+click, marquee), move, scale, rotate, resize
## bleachers, delete (right click, Suppr).

const DecorEdit := preload("res://ui/screens/track_editor/decor_edit.gd")

const HANDLE_HIT_PX := 12.0
const MIN_MARQUEE := 2.0

var ctx: RefCounted ## editor_tools.gd
var _mode := "" ## "", "move", "scale", "rotate", "resize", "marquee"
var _handle := ""
var _snaps: Array[Dictionary] = []
var _start := Vector2.ZERO
var _pivot := Vector2.ZERO
var _start_dist := 1.0
var _start_angle := 0.0
var _additive := false


func _init(p_ctx: RefCounted) -> void:
	ctx = p_ctx


func handle(event: InputEvent) -> bool:
	var st: TrackEditorState = ctx.st
	var mm := event as InputEventMouseMotion
	if mm != null:
		var w: Vector2 = ctx.to_world(mm.position)
		if st.is_placing():
			st.ghost_pos = w
			st.ghost_on = true
			st.selection_changed.emit()
		elif _mode == "marquee":
			st.marquee = Rect2(_start, Vector2.ZERO).expand(w)
			st.selection_changed.emit()
		elif _mode != "":
			_drag_to(w)
		return _mode != ""
	var mb := event as InputEventMouseButton
	if mb == null:
		return false
	var world: Vector2 = ctx.to_world(mb.position)
	if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
		var hit := DecorEdit.hit_index(ctx.ed.doc.decorations, world)
		if hit >= 0:
			_end_drag()
			_delete([hit])
		return hit >= 0
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return false
	if mb.pressed:
		if st.is_placing():
			_place(world)
		else:
			_press_select(world, mb.position, mb.shift_pressed)
	else:
		_end_drag()
	return true


## Deletes the selected items; false when nothing is selected.
func delete_selected() -> bool:
	if ctx.st.decor.is_empty():
		return false
	_delete(ctx.st.decor)
	return true


## The ghost leaves the board with the mouse.
func hide_ghost() -> void:
	ctx.st.ghost_on = false
	ctx.st.selection_changed.emit()


func _place(world: Vector2) -> void:
	var st: TrackEditorState = ctx.st
	var items: Array[TrackDecor.Item] = ctx.ed.doc.decorations
	var why := DecorEdit.place_blocker(items, st.brush)
	if why != "":
		ctx.warn(why)
		return
	if not ctx.edit():
		return
	items.append(DecorEdit.make_item(st.brush, ctx.clamp_world(world), st.place_seed(st.brush)))
	st.roll_seed(st.brush)
	if st.brush == TrackDecor.BLEACHERS:
		# Bleachers: switch to selection to resize them at once (v1).
		st.set_brush(TrackEditorState.SELECT)
		st.set_decor_selection([items.size() - 1])
	else:
		st.selection_changed.emit()
	ctx.ed.notify(TrackEditorDoc.DECOR)


func _press_select(world: Vector2, screen: Vector2, shift: bool) -> void:
	var st: TrackEditorState = ctx.st
	var items: Array[TrackDecor.Item] = ctx.ed.doc.decorations
	var handle := _handle_at(screen)
	if handle != "":
		_begin(handle, world)
		return
	var hit := DecorEdit.hit_index(items, world)
	if hit >= 0:
		if shift:
			var sel := st.decor.duplicate()
			if hit in sel:
				sel.erase(hit)
			else:
				sel.append(hit)
			st.set_decor_selection(sel)
			return
		if not hit in st.decor:
			st.set_decor_selection([hit])
		_begin("move", world)
		return
	_additive = shift
	if not shift:
		st.decor.clear()
	_mode = "marquee"
	_start = world
	st.marquee = Rect2(world, Vector2.ZERO)
	st.marquee_on = true
	st.selection_changed.emit()


func _begin(mode: String, world: Vector2) -> void:
	var st: TrackEditorState = ctx.st
	var items: Array[TrackDecor.Item] = ctx.ed.doc.decorations
	if st.decor.is_empty() or not ctx.begin():
		return
	_handle = mode.trim_prefix("resize:") if mode.begins_with("resize:") else ""
	_mode = "resize" if _handle != "" else mode
	_start = world
	_snaps.clear()
	for i in st.decor:
		_snaps.append({"index": i, "item": DecorEdit.copy(items[i])})
	_pivot = items[st.decor[0]].position if st.decor.size() == 1 else DecorEdit.group_rect(items, st.decor).get_center()
	_start_dist = maxf((world - _pivot).length(), 1.0)
	_start_angle = (world - _pivot).angle()


func _drag_to(world: Vector2) -> void:
	var items: Array[TrackDecor.Item] = ctx.ed.doc.decorations
	match _mode:
		"move":
			DecorEdit.apply_move(items, _snaps, world - _start)
		"scale":
			DecorEdit.apply_scale(items, _snaps, _pivot, (world - _pivot).length() / _start_dist)
		"rotate":
			DecorEdit.apply_rotate(items, _snaps, _pivot, (world - _pivot).angle() - _start_angle)
		"resize":
			if _snaps.size() == 1:
				DecorEdit.apply_resize(items[int(_snaps[0]["index"])], _snaps[0]["item"], _handle, world)
	for s in _snaps:
		var item := items[int(s["index"])]
		item.position = ctx.clamp_world(item.position)
	ctx.ed.notify(TrackEditorDoc.DECOR)


func _end_drag() -> void:
	var st: TrackEditorState = ctx.st
	if _mode == "marquee":
		_finish_marquee(st)
	elif _mode != "":
		ctx.ed.end_gesture(TrackEditorDoc.DECOR)
	_mode = ""
	_handle = ""
	_snaps.clear()


func _finish_marquee(st: TrackEditorState) -> void:
	st.marquee_on = false
	var rect := st.marquee
	var picked: Array[int] = []
	if _additive:
		picked = st.decor.duplicate()
	if rect.size.x >= MIN_MARQUEE or rect.size.y >= MIN_MARQUEE:
		var items: Array[TrackDecor.Item] = ctx.ed.doc.decorations
		for i in items.size():
			if rect.has_point(items[i].position) and not i in picked:
				picked.append(i)
	st.set_decor_selection(picked)


## "rotate", "scale", "resize:<n|ne|e|…>" under [param screen], or "".
func _handle_at(screen: Vector2) -> String:
	var st: TrackEditorState = ctx.st
	var items: Array[TrackDecor.Item] = ctx.ed.doc.decorations
	if st.decor.is_empty():
		return ""
	var board: EditorBoard = ctx.board
	var near := func(world: Vector2) -> bool: return screen.distance_to(board.world_to_screen(world)) <= HANDLE_HIT_PX
	if st.decor.size() == 1:
		var item := items[st.decor[0]]
		if near.call(DecorEdit.rotate_handle(item)):
			return "rotate"
		var ids := ["nw", "ne", "se", "sw"]
		var corners := DecorEdit.corners(item)
		for i in 4:
			if near.call(corners[i]):
				return "resize:" + ids[i] if DecorEdit.uses_free_size(item) else "scale"
		if DecorEdit.uses_free_size(item):
			var mids := DecorEdit.edge_mids(item)
			var edge_ids := ["n", "e", "s", "w"]
			for i in 4:
				if near.call(mids[i]):
					return "resize:" + edge_ids[i]
		return ""
	var rect := DecorEdit.group_rect(items, st.decor)
	if near.call(DecorEdit.group_rotate_handle(rect)):
		return "rotate"
	for p in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
		if near.call(p):
			return "scale"
	return ""


func _delete(indices: Array[int]) -> void:
	if not ctx.edit():
		return
	var order := indices.duplicate()
	order.sort()
	order.reverse()
	var items: Array[TrackDecor.Item] = ctx.ed.doc.decorations
	for i in order:
		if i >= 0 and i < items.size():
			items.remove_at(i)
	ctx.st.set_decor_selection([])
	ctx.ed.notify(TrackEditorDoc.DECOR)
