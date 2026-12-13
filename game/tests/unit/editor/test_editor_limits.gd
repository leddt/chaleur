extends GutTest

## Editor review fixes at the tool level: read-only drags warn, the
## TrackDocGuard caps are enforced while editing (points, scenery, bleachers,
## map bounds), and a plain click never touches the undo / redo history.

const Tools := preload("res://ui/screens/track_editor/editor_tools.gd")
const SpaceEdit := preload("res://ui/screens/track_editor/space_edit.gd")
const DecorEdit := preload("res://ui/screens/track_editor/decor_edit.gd")

var board: EditorBoard
var ed: TrackEditorDoc
var st: TrackEditorState
var tools: Tools
var messages: Array[String] = []


func before_each() -> void:
	TrackLibrary.builtin_writable_override = false
	messages.clear()


func after_each() -> void:
	TrackLibrary.builtin_writable_override = null


func _setup(doc_ed: TrackEditorDoc) -> void:
	ed = doc_ed
	st = TrackEditorState.new()
	board = EditorBoard.new()
	board.size = Vector2(1000, 700)
	add_child_autofree(board)
	tools = Tools.new(ed, st, board)
	tools.message.connect(func(text: String, _kind: StringName) -> void: messages.append(text))
	board.input_handler = tools.handle
	st.model = TrackModel.from_document(ed.doc, "t")
	board.show_track(st.model)


func _button(at: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = at
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	tools.handle(e)


func _drag_to(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	tools.handle(e)


func test_read_only_drag_warns_once() -> void:
	_setup(TrackEditorDoc.open("limoilou"))
	assert_true(ed.read_only)
	var p := board.world_to_screen(ed.doc.spline.get_point(3).position)
	var before := ed.to_dict()
	_button(p, true)
	assert_eq(messages.size(), 0, "a click alone says nothing")
	_drag_to(p + Vector2(40, 0))
	_drag_to(p + Vector2(80, 0))
	_button(p + Vector2(80, 0), false)
	assert_eq(messages, [Txt.Editor.LOCKED] as Array[String], "one warning per gesture")
	assert_eq(ed.to_dict(), before)


func test_click_on_a_point_keeps_redo() -> void:
	var e := TrackEditorDoc.create_new("Test")
	e.mark_saved()
	_setup(e)
	assert_true(ed.checkpoint())
	ed.doc.start_heat = 3
	ed.notify(TrackEditorDoc.META)
	assert_true(ed.undo())
	var p := board.world_to_screen(ed.doc.spline.get_point(1).position)
	_button(p, true)
	_button(p, false)
	assert_true(ed.can_redo())
	assert_true(ed.redo())
	assert_eq(ed.doc.start_heat, 3)


func test_undo_is_refused_during_a_drag() -> void:
	var e := TrackEditorDoc.create_new("Test")
	e.mark_saved()
	_setup(e)
	assert_true(ed.checkpoint())
	ed.doc.start_heat = 3
	ed.notify(TrackEditorDoc.META)
	var p := board.world_to_screen(ed.doc.spline.get_point(1).position)
	_button(p, true)
	_drag_to(p + Vector2(30, 10))
	assert_false(ed.can_undo())
	assert_false(ed.undo(), "Ctrl+Z mid-drag would let the drag edit a restored document")
	_button(p + Vector2(30, 10), false)
	assert_true(ed.undo(), "the drag")
	assert_true(ed.undo(), "the heat edit")
	assert_eq(ed.doc.start_heat, TrackDocument.create_default("x").start_heat)


func test_points_are_capped_and_kept_on_the_map() -> void:
	var e := TrackEditorDoc.create_new("Test")
	e.mark_saved()
	_setup(e)
	var p := board.world_to_screen(ed.doc.spline.get_point(0).position)
	_button(p, true)
	_drag_to(board.world_to_screen(Vector2(TrackDocGuard.MAX_COORD * 3.0, 0.0)))
	_button(p, false)
	assert_true(absf(ed.doc.spline.get_point(0).position.x) <= TrackDocGuard.MAX_COORD)
	while ed.doc.spline.point_count() < TrackDocGuard.MAX_POINTS:
		var cp := TrackSpline.ControlPoint.new()
		cp.position = ed.doc.spline.get_point(ed.doc.spline.point_count() - 1).position + Vector2(1, 1)
		ed.doc.spline.points.append(cp)
	var n := ed.doc.spline.point_count()
	st.select_point(0)
	var mid := ed.doc.spline.get_point(1).position.lerp(ed.doc.spline.get_point(2).position, 0.5)
	var on_curve := mid
	for b in ed.doc.spline.baked_points(2.0):
		if b.distance_to(mid) < on_curve.distance_to(mid) or on_curve == mid:
			on_curve = b
	tools.trace._press(ed.doc.spline, on_curve, false)
	assert_eq(ed.doc.spline.point_count(), n, "no point past MAX_POINTS")
	assert_eq(messages.back(), Txt.Editor.POINT_MAX_REASON % TrackDocGuard.MAX_POINTS)


func test_scenery_caps() -> void:
	var items: Array[TrackDecor.Item] = []
	assert_eq(DecorEdit.place_blocker(items, TrackDecor.BLEACHERS), "")
	for i in TrackDocGuard.MAX_BLEACHERS:
		items.append(DecorEdit.make_item(TrackDecor.BLEACHERS, Vector2(i, 0), 1))
	assert_eq(DecorEdit.place_blocker(items, TrackDecor.BLEACHERS),
			Txt.Editor.BLEACHERS_MAX_REASON % TrackDocGuard.MAX_BLEACHERS)
	assert_eq(DecorEdit.place_blocker(items, TrackDecor.TREE), "")
	while items.size() < TrackDocGuard.MAX_DECORATIONS:
		items.append(DecorEdit.make_item(TrackDecor.TREE, Vector2.ZERO, 1))
	assert_eq(DecorEdit.place_blocker(items, TrackDecor.TREE),
			Txt.Editor.DECOR_MAX_REASON % TrackDocGuard.MAX_DECORATIONS)
