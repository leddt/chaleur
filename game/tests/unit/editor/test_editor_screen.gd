extends GutTest

## The editor screen itself (route &"track_editor") on a scratch player
## folder: Ctrl+S from a focused text field, the field keeps Ctrl+Z, the
## three-way leave dialog (save is the default), going back selects the
## edited track, unsaved copies of built-ins, and the window close request.

const Scene := preload("res://ui/screens/track_editor.tscn")
const LeaveModal := preload("res://ui/screens/track_editor/leave_modal.gd")
const Mode := TrackEditorState.Mode
const SCRATCH := "user://test_editor_screen"

var _screen: Node
var _changer: Callable
var _fade := 0.0


func before_each() -> void:
	_wipe()
	TrackLibrary.user_dir = SCRATCH
	TrackLibrary.builtin_writable_override = false
	TrackLibrary.clear_cache()
	_changer = Router.scene_changer
	_fade = Router.transition_seconds
	Router.transition_seconds = 0.0
	Router.scene_changer = func(_s: PackedScene) -> Error: return OK


func after_each() -> void:
	for n in get_tree().root.get_children():
		if n is LeaveModal:
			n.queue_free()
	if is_instance_valid(_screen):
		_screen.queue_free()
	await wait_physics_frames(2)
	Router._history.clear()
	Router.current_route = &""
	Router._params = {}
	Router.scene_changer = _changer
	Router.transition_seconds = _fade
	TrackLibrary.builtin_writable_override = null
	TrackLibrary.user_dir = TrackLibrary.USER_DIR
	TrackLibrary.clear_cache()
	_wipe()


func _wipe() -> void:
	if DirAccess.dir_exists_absolute(SCRATCH):
		for f in DirAccess.get_files_at(SCRATCH):
			DirAccess.remove_absolute(SCRATCH.path_join(f))
		DirAccess.remove_absolute(SCRATCH)


## Opens the editor as if coming from « Circuits » (which had limoilou selected).
func _open(params: Dictionary) -> Node:
	Router.current_route = &"tracks"
	Router._params = {"track_id": "limoilou"}
	await Router.go(&"track_editor", params)
	_screen = Scene.instantiate()
	add_child(_screen)
	await wait_physics_frames(3)
	return _screen


func _key(code: Key, ctrl: bool = false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	e.ctrl_pressed = ctrl
	get_viewport().push_input(e)
	var up := e.duplicate() as InputEventKey
	up.pressed = false
	get_viewport().push_input(up)


func _modal() -> Node:
	for n in get_tree().root.get_children():
		if n is LeaveModal and not n.is_queued_for_deletion():
			return n
	return null


func _copy_params() -> Dictionary:
	return {"copy_of": "limoilou", "name": "Limoilou (copie)"}


func test_builtin_opens_as_an_unsaved_copy() -> void:
	var e := await _open(_copy_params())
	assert_true(e.ed.is_new() and e.ed.is_dirty())
	assert_false(e.ed.read_only)
	assert_eq(e.ed.doc.name, "Limoilou (copie)")
	assert_true(e.banner.visible, "the unsaved-copy banner")
	assert_true(TrackLibrary.list_user().is_empty(), "nothing written yet")


func test_ctrl_s_saves_while_the_name_field_has_focus() -> void:
	var e := await _open(_copy_params())
	e.set_mode(Mode.SETTINGS)
	var field: LineEdit = e.inspector.current().name_edit
	field.grab_focus()
	await wait_physics_frames(1)
	_key(KEY_S, true)
	await wait_physics_frames(2)
	assert_eq(e.ed.track_id, "user:limoilou_copie", "Ctrl+S is never swallowed by a text field")
	assert_false(e.ed.is_dirty())
	assert_false(field.has_focus(), "the field let go")


func test_ctrl_z_in_a_field_stays_with_the_field() -> void:
	var e := await _open(_copy_params())
	assert_true(e.ed.checkpoint())
	e.ed.doc.start_heat = 5
	e.ed.notify(TrackEditorDoc.META)
	e.set_mode(Mode.SETTINGS)
	var field: LineEdit = e.inspector.current().name_edit
	field.grab_focus()
	await wait_physics_frames(1)
	_key(KEY_Z, true)
	await wait_physics_frames(1)
	assert_eq(e.ed.doc.start_heat, 5, "the track edit is not undone from the name field")
	field.release_focus()
	_key(KEY_Z, true)
	await wait_physics_frames(1)
	assert_ne(e.ed.doc.start_heat, 5, "outside a field, Ctrl+Z undoes the track")


func test_enter_on_a_field_gives_the_keyboard_back() -> void:
	var e := await _open(_copy_params())
	e.set_mode(Mode.SETTINGS)
	var field: LineEdit = e.inspector.current().name_edit
	field.grab_focus()
	field.text_submitted.emit(field.text)
	assert_false(field.has_focus())


func test_leave_dialog_saves_by_default_and_selects_the_track() -> void:
	var e := await _open(_copy_params())
	e._go_back()
	await wait_physics_frames(2)
	var m := _modal()
	assert_not_null(m, "unsaved changes: the dialog")
	assert_true(m.save_button.has_focus(), "Entrée = Enregistrer et quitter (the safe action)")
	assert_string_contains(Txt.Editor.LEAVE_BODY_NEW, "tout le circuit")
	m.save_button.pressed.emit()
	await wait_physics_frames(3)
	assert_eq(e.ed.track_id, "user:limoilou_copie")
	assert_eq(Router.current_route, &"tracks")
	assert_eq(Router.params().get("track_id"), "user:limoilou_copie", "« Circuits » selects the edited track")


func test_leave_without_saving_writes_nothing() -> void:
	var e := await _open(_copy_params())
	e._go_back()
	await wait_physics_frames(2)
	var m := _modal()
	m.discard_button.pressed.emit()
	await wait_physics_frames(3)
	assert_true(TrackLibrary.list_user().is_empty(), "an untouched copy leaves no file")
	assert_eq(Router.current_route, &"tracks")
	assert_eq(Router.params().get("track_id"), "limoilou")


func test_cancel_keeps_editing() -> void:
	var e := await _open(_copy_params())
	e._go_back()
	await wait_physics_frames(2)
	_modal().cancel_button.pressed.emit()
	await wait_physics_frames(2)
	assert_eq(Router.current_route, &"track_editor")
	assert_true(e.ed.is_dirty())


func test_window_close_asks_when_dirty() -> void:
	var e := await _open(_copy_params())
	e.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await wait_physics_frames(2)
	var m := _modal()
	assert_not_null(m, "closing the window asks instead of losing the work")
	m.cancel_button.pressed.emit()
	await wait_physics_frames(2)
	assert_eq(Router.current_route, &"track_editor")


func test_save_is_blocked_in_the_dialog_when_the_track_has_errors() -> void:
	var e := await _open({"new": true})
	e._go_back()
	await wait_physics_frames(2)
	var m := _modal()
	assert_ne(m.save_button.disabled_reason(), "", "a new oval has no corner yet")
	assert_true(m.cancel_button.has_focus())
	m.cancel_button.pressed.emit()
