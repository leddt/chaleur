extends GutTest

## Editor tools driven with synthetic mouse events on a real EditorBoard:
## drags are one undo step, inserts / removes / type cycling, space and
## corner-sign picking, décor placing / marquee / delete, read-only guard.

const Tools := preload("res://ui/screens/track_editor/editor_tools.gd")
const SpaceEdit := preload("res://ui/screens/track_editor/space_edit.gd")

var board: EditorBoard
var ed: TrackEditorDoc
var st: TrackEditorState
var tools: Tools


func _setup(doc_ed: TrackEditorDoc) -> void:
	ed = doc_ed
	st = TrackEditorState.new()
	board = EditorBoard.new()
	board.size = Vector2(1000, 700)
	add_child_autofree(board)
	tools = Tools.new(ed, st, board)
	board.input_handler = tools.handle
	st.model = TrackModel.from_document(ed.doc, "t")
	board.show_track(st.model)


func _playable() -> TrackEditorDoc:
	var e := TrackEditorDoc.create_new("Test")
	for s in [8, 22, 36]:
		SpaceEdit.toggle_corner(e.doc, s, 4)
	e.mark_saved()
	return e


func _screen(world: Vector2) -> Vector2:
	return board.world_to_screen(world)


func _click(at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT, double: bool = false, shift: bool = false) -> void:
	_button(at, button, true, double, shift)
	_button(at, button, false)


func _button(at: Vector2, button: MouseButton, pressed: bool, double: bool = false, shift: bool = false) -> bool:
	var e := InputEventMouseButton.new()
	e.position = at
	e.button_index = button
	e.pressed = pressed
	e.double_click = double
	e.shift_pressed = shift
	return tools.handle(e)


func _move(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	tools.handle(e)


func test_dragging_a_point_is_one_undo_step() -> void:
	_setup(_playable())
	var p0 := ed.doc.spline.get_point(1).position
	_button(_screen(p0), MOUSE_BUTTON_LEFT, true)
	assert_eq(st.point, 1)
	for i in 4:
		_move(_screen(p0) + Vector2(10 * (i + 1), 0))
	_button(_screen(p0) + Vector2(40, 0), MOUSE_BUTTON_LEFT, false)
	assert_almost_eq(ed.doc.spline.get_point(1).position.x, p0.x + 40.0 / board.zoom(), 0.5)
	assert_true(ed.undo())
	assert_eq(ed.doc.spline.get_point(1).position, p0)
	assert_false(ed.can_undo())


func test_click_on_road_inserts_right_click_removes_double_click_cycles() -> void:
	_setup(_playable())
	var on_curve := ed.doc.spline.to_curve2d().get_closest_point(Vector2(300, -250))
	_click(_screen(on_curve))
	assert_eq(ed.doc.spline.point_count(), 5)
	assert_eq(st.point, 1)
	_click(_screen(ed.doc.spline.get_point(2).position), MOUSE_BUTTON_LEFT, true)
	assert_eq(ed.doc.spline.get_point(2).type, TrackSpline.PointType.TENSION)
	assert_true(_button(_screen(ed.doc.spline.get_point(1).position), MOUSE_BUTTON_RIGHT, true))
	assert_eq(ed.doc.spline.point_count(), 4)
	assert_false(_button(_screen(Vector2.ZERO), MOUSE_BUTTON_RIGHT, true), "right click elsewhere pans")


func test_read_only_selects_but_never_edits() -> void:
	TrackLibrary.builtin_writable_override = false
	_setup(TrackEditorDoc.open("limoilou"))
	TrackLibrary.builtin_writable_override = null
	var before := ed.to_dict()
	var p := ed.doc.spline.get_point(2).position
	_button(_screen(p), MOUSE_BUTTON_LEFT, true)
	_move(_screen(p) + Vector2(60, 30))
	_button(_screen(p) + Vector2(60, 30), MOUSE_BUTTON_LEFT, false)
	assert_eq(st.point, 2, "selection works")
	watch_signals(tools)
	tools.trace.delete_selected()
	assert_signal_emitted(tools, "message")
	assert_eq(ed.to_dict(), before)


func test_spaces_pick_and_corner_sign_drag() -> void:
	_setup(_playable())
	st.set_mode(TrackEditorState.Mode.SPACES)
	var g := 12
	_click(_screen(st.model.space_center(st.model.geom_to_play(g))))
	assert_eq(st.space, g)
	var corner := st.model.corners()[1]
	var sign := _screen(board.badge_world_position(corner))
	_button(sign, MOUSE_BUTTON_LEFT, true)
	assert_eq(st.space, corner.geom_space, "clicking a sign selects its corner")
	_move(sign + Vector2(30, 0))
	_button(sign + Vector2(30, 0), MOUSE_BUTTON_LEFT, false)
	var spec := SpaceEdit.corner_at(ed.doc, corner.geom_space)
	assert_almost_eq(spec.badge_offset.x, 30.0 / board.zoom(), 0.5)
	assert_true(ed.undo())
	assert_eq(SpaceEdit.corner_at(ed.doc, corner.geom_space).badge_offset, Vector2.ZERO)


func test_sectors_pick() -> void:
	_setup(_playable())
	st.set_mode(TrackEditorState.Mode.SECTORS)
	_click(_screen(st.model.space_center(st.model.geom_to_play(30))))
	assert_eq(st.sector, SpaceEdit.sector_index_at(ed.doc, st.space_count(), 30))
	tools.spaces.toggle_sector_flip()
	assert_eq(ed.doc.flipped_sectors.size(), 1)


func test_decor_place_marquee_delete() -> void:
	_setup(_playable())
	st.set_mode(TrackEditorState.Mode.DECOR)
	st.set_brush(TrackDecor.TREE)
	var seed_before := st.place_seed(TrackDecor.TREE)
	_click(_screen(Vector2(-100, 0)))
	_click(_screen(Vector2(100, 0)))
	assert_eq(ed.doc.decorations.size(), 2)
	assert_eq(ed.doc.decorations[0].rng_seed, seed_before, "places the previewed shape")
	assert_ne(st.place_seed(TrackDecor.TREE), seed_before, "next item gets a new shape")
	st.set_brush(TrackDecor.BLEACHERS)
	_click(_screen(Vector2(0, 120)))
	assert_eq(st.brush, TrackEditorState.SELECT, "bleachers switch to selection")
	assert_eq(st.decor, [2] as Array[int])
	_button(_screen(Vector2(-200, -60)), MOUSE_BUTTON_LEFT, true)
	_move(_screen(Vector2(200, 60)))
	_button(_screen(Vector2(200, 60)), MOUSE_BUTTON_LEFT, false)
	assert_eq(st.decor, [0, 1] as Array[int], "marquee picks item centres")
	assert_true(tools.delete_selection())
	assert_eq(ed.doc.decorations.size(), 1)
	assert_true(ed.undo())
	assert_eq(ed.doc.decorations.size(), 3)


func test_escape_drops_the_place_tool() -> void:
	_setup(_playable())
	st.set_mode(TrackEditorState.Mode.DECOR)
	st.set_brush(TrackDecor.ROCK)
	assert_true(tools.cancel())
	assert_eq(st.brush, TrackEditorState.SELECT)
	assert_false(tools.cancel())
