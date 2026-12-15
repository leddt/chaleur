class_name TrackPicker
extends VBoxContainer
## Scrolling list of tracks for any number of them: « Circuits officiels »
## then « Mes circuits » (each row: thumbnail, name, kind badge, stats), a
## search field from TrackPickerModel.SEARCH_THRESHOLD tracks, and an empty
## state for « Mes circuits » with a « Créer un circuit » call to action.
## Keyboard: ↑/↓ move the selection, Entrée / double click activate, typing
## in the search field filters (↓ goes back to the list). With
## [member type_to_search], letters typed on a row go to the search field
## (dialogs; not the manager, whose letters are shortcuts).
##
## [codeblock]
## var picker := TrackPicker.new()
## picker.playable_only = true            # race pickers
## picker.reload("limoilou")
## picker.track_selected.connect(func(id: String) -> void: ...)
## picker.track_activated.connect(...)    # Entrée / double click
## picker.create_requested.connect(...)   # empty state CTA
## [/codeblock]

signal track_selected(track_id: String)
signal track_activated(track_id: String)
signal create_requested

const Model := preload("res://ui/kit/track_picker_model.gd")
const Row := preload("res://ui/kit/track_picker_row.gd")

## List only tracks without validator errors (race pickers).
var playable_only := true
## Show the « Créer un circuit » button in the empty « Mes circuits » group.
var show_create := true
## Printable keys typed while a row has focus start a search.
var type_to_search := false
var model := Model.new()
var search: LineEdit
var scroll: ScrollContainer
var _list: VBoxContainer
var _group := ButtonGroup.new()
var _rows: Dictionary = {} ## id -> Row


func _init() -> void:
	add_theme_constant_override(&"separation", 8)
	search = LineEdit.new()
	search.placeholder_text = Txt.Tracks.PICKER_SEARCH
	search.clear_button_enabled = true
	search.right_icon = Icons.tex(&"eye", 18, Look.TEXT_MUTED)
	search.text_changed.connect(_on_search)
	search.gui_input.connect(_on_search_input)
	add_child(search)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 4)
	scroll.add_child(_list)


## Re-reads TrackLibrary and selects [param select_id] (else keeps the
## current selection, else the first track).
func reload(select_id: String = "") -> void:
	set_tracks(TrackLibrary.list(playable_only), select_id)


## Shows [param infos] (tests, custom lists).
func set_tracks(infos: Array[TrackInfo], select_id: String = "") -> void:
	var keep := select_id if select_id != "" else model.selected_id
	model.set_tracks(infos)
	if not model.select(keep):
		model.selected_id = ""
		model.move(1)
	search.visible = model.needs_search()
	if not search.visible and model.is_filtered():
		search.text = ""
		model.set_filter("")
	_rebuild()


func selected_id() -> String:
	return model.selected_id


func selected_info() -> TrackInfo:
	return model.selected()


## Selects [param track_id] (scrolls to it); false if not listed.
func select(track_id: String, emit: bool = false) -> bool:
	if not model.select(track_id):
		return false
	_sync_rows()
	if emit:
		track_selected.emit(track_id)
	return true


## Gives focus to the selected row (or the first one).
func focus_selection() -> void:
	var row: Row = _rows.get(model.selected_id)
	if row == null and not _rows.is_empty():
		row = _rows.values()[0]
	if row != null:
		row.grab_focus()
		_scroll_to.call_deferred(row.info.id)


func row_of(track_id: String) -> Button:
	return _rows.get(track_id)


func row_count() -> int:
	return _rows.size()


func _rebuild() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_rows.clear()
	for builtin: bool in [true, false]:
		var items := model.group(builtin)
		var all_of_kind := model.tracks.filter(func(t: TrackInfo) -> bool: return t.is_builtin == builtin).size()
		if model.is_filtered() and items.is_empty():
			continue
		_list.add_child(Row.group_header(builtin, items.size() if model.is_filtered() else all_of_kind))
		for info in items:
			var row := Row.new()
			row.button_group = _group
			row.setup(info)
			row.pressed.connect(_on_row_pressed.bind(info.id))
			row.focus_entered.connect(_on_row_focus.bind(info.id))
			row.activated.connect(func(id: String) -> void: track_activated.emit(id))
			row.gui_input.connect(_on_row_input.bind(row))
			_list.add_child(row)
			_rows[info.id] = row
		if not builtin and items.is_empty() and not model.is_filtered():
			_list.add_child(_empty_state())
	if model.is_filtered() and _rows.is_empty():
		_list.add_child(_note(Txt.Tracks.PICKER_NO_MATCH.format({"text": model.filter_text.strip_edges()})))
	elif model.tracks.is_empty() and playable_only and not show_create:
		_list.add_child(_note(Txt.Tracks.PICKER_EMPTY))
	_sync_rows()


func _sync_rows() -> void:
	for id: String in _rows:
		(_rows[id] as Row).set_pressed_no_signal(id == model.selected_id)
	if _rows.has(model.selected_id) and is_inside_tree():
		_scroll_to.call_deferred(model.selected_id)


## Deferred: the row may have been rebuilt meanwhile.
func _scroll_to(track_id: String) -> void:
	var row: Row = _rows.get(track_id)
	if row != null and is_instance_valid(row) and row.is_inside_tree() and scroll.is_ancestor_of(row):
		scroll.ensure_control_visible(row)


func _empty_state() -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"Inset"
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 8)
	panel.add_child(col)
	var l := Label.new()
	l.theme_type_variation = &"Muted"
	l.text = Txt.Tracks.NO_USER_TRACKS
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(200, 0)
	col.add_child(l)
	if show_create:
		var b := KitButton.make(Txt.Tracks.PICKER_CREATE, KitButton.Variant.SECONDARY, &"plus")
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(func() -> void: create_requested.emit())
		b.name = &"CreateButton"
		col.add_child(b)
	return panel


func _note(text: String) -> Label:
	var l := Label.new()
	l.theme_type_variation = &"Muted"
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(200, 0)
	return l


func _on_row_pressed(track_id: String) -> void:
	if model.selected_id == track_id:
		_sync_rows()
		return
	model.select(track_id)
	_sync_rows()
	track_selected.emit(track_id)


## Keyboard focus moves the selection with it (↑/↓ between rows).
func _on_row_focus(track_id: String) -> void:
	if model.selected_id != track_id:
		_on_row_pressed(track_id)


func _on_search(text: String) -> void:
	var before := model.selected_id
	model.set_filter(text)
	model.ensure_visible_selection()
	_rebuild()
	if model.selected_id != before and model.selected_id != "":
		track_selected.emit(model.selected_id)


## Type-to-search: a letter typed on a row moves to the search field.
func _on_row_input(event: InputEvent, row: Control) -> void:
	var key := event as InputEventKey
	if not type_to_search or not search.visible or key == null or not key.pressed:
		return
	if key.unicode <= 32 or key.is_command_or_control_pressed() or key.alt_pressed:
		return
	search.grab_focus()
	search.insert_text_at_caret(char(key.unicode))
	_on_search(search.text)   # insert_text_at_caret does not emit text_changed
	row.accept_event()


func _on_search_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_down"):
		focus_selection()
		search.accept_event()
	elif event.is_action_pressed(&"ui_accept") and model.selected_id != "":
		track_activated.emit(model.selected_id)
		search.accept_event()
