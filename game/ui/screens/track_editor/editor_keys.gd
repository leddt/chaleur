extends Node
## Keyboard of the editor screen. Ctrl+S always saves, even while a text
## field has focus (the field lets go first); Ctrl+Z / Ctrl+Y stay with a
## focused text field (its own undo), else undo / redo the track. Échap
## drops the current tool, Suppr deletes the selection, F fits the view,
## 1–3 set the point type (Tracé), 1–4 pick the scenery tool (Décor).

var screen: Control ## track_editor.gd


func _init(p_screen: Control) -> void:
	screen = p_screen


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or screen.get(&"_leaving"):
		return
	if key.keycode == KEY_ESCAPE and screen.tools.cancel():
		get_viewport().set_input_as_handled()
		return
	if not key.is_command_or_control_pressed():
		return
	if key.keycode == KEY_S:
		get_viewport().gui_release_focus()
		screen.call(&"save")
		get_viewport().set_input_as_handled()
		return
	if typing():
		return   # the field's own undo / redo
	match key.keycode:
		KEY_Z:
			screen.call(&"redo" if key.shift_pressed else &"undo")
		KEY_Y:
			screen.call(&"redo")
		_:
			return
	get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.is_command_or_control_pressed():
		return
	if key.keycode in [KEY_DELETE, KEY_BACKSPACE] and screen.tools.delete_selection():
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_F:
		screen.board.fit_all()
		get_viewport().set_input_as_handled()
	elif key.keycode >= KEY_1 and key.keycode <= KEY_4 and digit(key.keycode - KEY_1):
		get_viewport().set_input_as_handled()


## A text field (name, a spin box's field) has the keyboard.
func typing() -> bool:
	return get_viewport().gui_get_focus_owner() is LineEdit


## Keys 1–3 (point type, Tracé) and 1–4 (décor tool). True if used.
func digit(i: int) -> bool:
	var st: TrackEditorState = screen.st
	if st.mode == TrackEditorState.Mode.TRACE and i < 3:
		screen.tools.trace.set_type(i as TrackSpline.PointType)
		return true
	if st.mode == TrackEditorState.Mode.DECOR:
		screen.inspector.current().call(&"pick_brush", i)
		return true
	return false
