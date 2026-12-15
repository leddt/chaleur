extends "res://ui/screens/common/screen_base.gd"
## Track editor (route &"track_editor", params {"track_id": id}, {"new": true}
## or {"copy_of": id, "name": copy name}: an unsaved copy, written only on
## Enregistrer / Essayer). Modes Tracé / Cases / Secteurs / Décor / Couleurs /
## Réglages edit the track on the race board itself; undo / redo, live
## validation, save, save as copy, « Essayer ». Built-in tracks open
## read-only unless TrackLibrary.can_write_builtin(). Leaving (Retour, Échap,
## closing the window) with unsaved changes asks first (LeaveModal); going
## back selects the edited track on the previous screen. The track's song
## plays (soft `lobby` mix) and follows the « Musique » choice at once; the
## next screen brings the main theme back. Parts live in
## ui/screens/track_editor/ (keyboard: editor_keys.gd).

const Tools := preload("res://ui/screens/track_editor/editor_tools.gd")
const Overlay := preload("res://ui/screens/track_editor/editor_overlay.gd")
const View := preload("res://ui/screens/track_editor/editor_view.gd")
const Toolbar := preload("res://ui/screens/track_editor/editor_toolbar.gd")
const InspectorPanel := preload("res://ui/screens/track_editor/inspector_panel.gd")
const IO := preload("res://ui/screens/track_editor/editor_io.gd")
const Chrome := preload("res://ui/screens/track_editor/editor_chrome.gd")
const SpaceEdit := preload("res://ui/screens/track_editor/space_edit.gd")
const Keys := preload("res://ui/screens/track_editor/editor_keys.gd")
const LeaveModal := preload("res://ui/screens/track_editor/leave_modal.gd")
## Mix played while editing: soft and not tiring, with the track's own song.
const EDIT_MUSIC_CONTEXT := &"lobby"

var ed: TrackEditorDoc
var st := TrackEditorState.new()
var board: EditorBoard
var tools: Tools
var view: View
var toolbar: Toolbar
var inspector: InspectorPanel
var banner: PanelContainer
var banner_label: Label
var hint_label: Label
var summary_label: Label
var save_button: KitButton
var copy_button: KitButton
var try_button: KitButton
var _leaving := false
var _refresh_queued := false


func _build() -> void:
	music_context = &""
	_open(route_params())
	for side: String in ["left", "right", "bottom"]:
		body.add_theme_constant_override("margin_" + side, 12)
	body.add_theme_constant_override(&"margin_top", 8)
	var col := Ui.vbox(8)
	body.add_child(col)
	banner = Chrome.banner()
	banner_label = banner.get_meta(&"label")
	col.add_child(banner)
	toolbar = Toolbar.new()
	col.add_child(toolbar)
	var main := Ui.hbox(10)
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(main)
	var frame := Ui.panel(&"Inset", 0)
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_child(frame)
	board = EditorBoard.new()
	board.time_scale = 0.0
	frame.add_child(board)
	tools = Tools.new(ed, st, board)
	board.input_handler = tools.handle
	var overlay := Overlay.new()
	overlay.setup(ed, st, tools, board)
	board.add_overlay(overlay)
	inspector = InspectorPanel.new()
	inspector.setup(ed, st, tools)
	main.add_child(inspector)
	var status := Chrome.status_bar()
	hint_label = status.get_meta(&"hint")
	summary_label = status.get_meta(&"summary")
	col.add_child(status)
	_make_actions()
	view = View.new()
	add_child(view)
	view.setup(ed, st, board, overlay)
	_wire(overlay)
	add_child(Keys.new(self))
	inspector.validation.show_issues(view.issues)
	_refresh_now()
	get_tree().set_auto_accept_quit(false)


func _exit_tree() -> void:
	get_tree().set_auto_accept_quit(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and ed != null:
		_leave(true)


func _open(params: Dictionary) -> void:
	var id := str(params.get("track_id", ""))
	var source := str(params.get("copy_of", ""))
	if source != "":
		ed = TrackEditorDoc.open_copy(source, str(params.get("name", IO.new_track_name())))
		id = source
	elif id != "" and not bool(params.get("new", false)):
		ed = TrackEditorDoc.open(id)
	if ed == null:
		ed = TrackEditorDoc.create_new(IO.new_track_name())
		if id != "":
			_toast.call_deferred(Txt.Editor.OPEN_FAILED, &"danger")


func _wire(overlay: Node2D) -> void:
	ed.changed.connect(view.on_changed)
	ed.changed.connect(func(_kind: StringName) -> void: _refresh_all())
	st.selection_changed.connect(_refresh_all)
	view.model_rebuilt.connect(_refresh_all)
	view.issues_changed.connect(func(issues: Array[Dictionary]) -> void:
		inspector.validation.show_issues(issues)
		_refresh_actions())
	tools.message.connect(_toast)
	board.zoom_changed.connect(func(_z: float) -> void: overlay.queue_redraw())
	board.mouse_exited.connect(tools.decor.hide_ghost)
	toolbar.mode_picked.connect(set_mode)
	toolbar.undo_pressed.connect(undo)
	toolbar.redo_pressed.connect(redo)
	toolbar.fit_pressed.connect(func() -> void: board.fit_all())
	toolbar.cars_toggled.connect(func(on: bool) -> void:
		st.show_cars = on
		view.sync_cars())


func set_mode(mode: int) -> void:
	st.set_mode(mode as TrackEditorState.Mode)
	toolbar.set_mode(mode)


func undo() -> void:
	if ed.undo():
		st.clamp_to(ed)


func redo() -> void:
	if ed.redo():
		st.clamp_to(ed)


## Validates now, then saves (Ctrl+S, « Enregistrer »).
func save() -> bool:
	view.flush()
	view.validate()
	return IO.save(self, ed, view.issues)


## Coalesced to once per frame (drags notify on every mouse motion).
func _refresh_all() -> void:
	if not _refresh_queued:
		_refresh_queued = true
		_refresh_now.call_deferred()


func _refresh_now() -> void:
	_refresh_queued = false
	if view == null or not is_inside_tree():
		return
	var title := ed.doc.name if ed.doc.name != "" else Txt.Tracks.NEW_TRACK_NAME
	set_header(title + (Txt.Editor.DIRTY_MARK if ed.is_dirty() else ""),
			"%s · %s" % [Txt.Editor.EYEBROW, Txt.Tracks.kind_badge(ed.is_builtin())])
	toolbar.refresh(ed)
	inspector.refresh()
	ScreenMusic.play(ed.song(), EDIT_MUSIC_CONTEXT)
	Chrome.show_banner(banner, ed)
	hint_label.text = Txt.Editor.hint(Chrome.hint_key(ed, st))
	var n := st.space_count()
	summary_label.text = Txt.Editor.summary(n, ed.doc.corners.size(), SpaceEdit.sectors(ed.doc, n).size())
	_refresh_actions()


func _refresh_actions() -> void:
	var block := IO.save_block(ed, view.issues)
	if block == "" and not ed.is_dirty() and not ed.is_new():
		block = Txt.Editor.SAVED_REASON
	save_button.set_disabled_reason(block)
	copy_button.text = Txt.Editor.DUPLICATE if ed.read_only else Txt.Editor.SAVE_COPY
	copy_button.variant = KitButton.Variant.PRIMARY if ed.read_only else KitButton.Variant.SECONDARY
	copy_button.set_disabled_reason(IO.copy_block(view.issues))
	save_button.visible = not ed.read_only
	var try_block := IO.copy_block(view.issues) if ed.read_only else IO.save_block(ed, view.issues)
	try_button.set_disabled_reason(try_block)


func _make_actions() -> void:
	try_button = KitButton.make(Txt.Editor.TRY, KitButton.Variant.SECONDARY, &"play")
	try_button.tooltip_text = Txt.Editor.TRY_TOOLTIP
	try_button.pressed.connect(func() -> void:
		view.flush()
		view.validate()
		IO.try_race(self, ed, view.issues))
	copy_button = KitButton.make(Txt.Editor.SAVE_COPY, KitButton.Variant.SECONDARY, &"plus")
	copy_button.tooltip_text = Txt.Editor.SAVE_COPY_TOOLTIP
	copy_button.pressed.connect(func() -> void:
		view.flush()
		view.validate()
		IO.save_copy(self, ed, view.issues))
	save_button = KitButton.make(Txt.Editor.SAVE, KitButton.Variant.PRIMARY, &"check")
	save_button.tooltip_text = Txt.Editor.SAVE_TOOLTIP
	save_button.pressed.connect(save)
	for b in [try_button, copy_button, save_button]:
		header_actions.add_child(b)


func _go_back() -> void:
	_leave(false)


## Retour / Échap ([param quit] false) or the window's close button: asks
## first when there are unsaved changes, then leaves.
func _leave(quit: bool) -> void:
	if _leaving or (Router.is_busy() and not quit):
		return
	if ed.is_dirty() and not ed.read_only:
		_leaving = true
		view.flush()
		view.validate()
		var title := ed.doc.name if ed.doc.name != "" else Txt.Tracks.NEW_TRACK_NAME
		var body := (Txt.Editor.LEAVE_BODY_NEW if ed.is_new() else Txt.Editor.LEAVE_BODY) % title
		var answer: StringName = await LeaveModal.ask(self, Txt.Editor.LEAVE_TITLE, body, IO.save_block(ed, view.issues))
		_leaving = false
		if answer == LeaveModal.CANCEL or (answer == LeaveModal.SAVE and not save()):
			return
	if quit:
		ScreenMusic.quit_game()
		return
	if Router.is_busy():
		return
	# The previous screen (« Circuits », setup) selects the track just edited.
	var patch := {"track_id": ed.track_id} if ed.track_id != "" else {}
	if Router.can_go_back():
		Router.back(patch)
	else:
		Router.go(&"tracks", patch)


func _toast(text: String, kind: StringName) -> void:
	KitToast.show_on(self, text, kind)
