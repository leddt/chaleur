extends RefCounted
## Routes board input to the tool of the current mode and gives the tools
## what they share: the document, the view state, screen↔world conversion and
## the read-only guard.

const ToolTrace := preload("res://ui/screens/track_editor/tool_trace.gd")
const ToolSpaces := preload("res://ui/screens/track_editor/tool_spaces.gd")
const ToolDecor := preload("res://ui/screens/track_editor/tool_decor.gd")

## Player-facing feedback (French text, toast kind).
signal message(text: String, kind: StringName)

var ed: TrackEditorDoc
var st: TrackEditorState
var board: EditorBoard
var trace: ToolTrace
var spaces: ToolSpaces
var decor: ToolDecor
## A press that could not start a gesture (read-only): the first drag warns.
var _locked_press := false


func _init(p_ed: TrackEditorDoc, p_st: TrackEditorState, p_board: EditorBoard) -> void:
	ed = p_ed
	st = p_st
	board = p_board
	trace = ToolTrace.new(self)
	spaces = ToolSpaces.new(self)
	decor = ToolDecor.new(self)


## Board input handler (EditorBoard.input_handler).
func handle(event: InputEvent) -> bool:
	_watch_locked_drag(event)
	match st.mode:
		TrackEditorState.Mode.TRACE:
			return trace.handle(event)
		TrackEditorState.Mode.SPACES, TrackEditorState.Mode.SECTORS:
			return spaces.handle(event)
		TrackEditorState.Mode.DECOR:
			return decor.handle(event)
	return false


## A drag is in progress (the model rebuild is throttled meanwhile).
func is_dragging() -> bool:
	return ed.in_gesture()


func to_world(screen: Vector2) -> Vector2:
	return board.screen_to_world(screen)


## World length of [param screen_px] at the current zoom.
func px(screen_px: float) -> float:
	return screen_px / maxf(board.world_to_px(1.0), 0.0001)


## Starts a drag gesture; false when read-only (the drag then warns once).
func begin() -> bool:
	if ed.begin_gesture():
		return true
	_locked_press = true
	return false


## [param world] kept inside the map (TrackDocGuard.MAX_COORD).
func clamp_world(world: Vector2) -> Vector2:
	var m := TrackDocGuard.MAX_COORD
	return world.clamp(Vector2(-m, -m), Vector2(m, m))


## Records an undo step before an edit; warns (once per gesture) when read-only.
func edit(tag: StringName = &"") -> bool:
	if ed.checkpoint(tag):
		return true
	warn(Txt.Editor.LOCKED)
	return false


func warn(text: String) -> void:
	message.emit(text, &"warning")


func _watch_locked_drag(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
		_locked_press = false
	var mm := event as InputEventMouseMotion
	if mm != null and _locked_press and mm.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_locked_press = false
		warn(Txt.Editor.LOCKED)


## Escape inside the board: drop the placing tool / selection. True if used.
func cancel() -> bool:
	if st.mode == TrackEditorState.Mode.DECOR and (st.is_placing() or not st.decor.is_empty()):
		st.set_brush(TrackEditorState.SELECT)
		st.set_decor_selection([])
		return true
	return false


## Suppr: deletes what is selected in the current mode. True if used.
func delete_selection() -> bool:
	match st.mode:
		TrackEditorState.Mode.TRACE:
			trace.delete_selected()
			return true
		TrackEditorState.Mode.DECOR:
			return decor.delete_selected()
	return false
