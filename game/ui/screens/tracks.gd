extends "res://ui/screens/common/screen_base.gd"
## « Circuits » (track manager): every built-in and player track in a
## TrackPicker, the selected one large with its stats and validation report,
## and the actions: Nouveau circuit (N), Modifier (Entrée / double click),
## Dupliquer (D), Renommer (R), Supprimer (S, confirmed), Essayer (E: quick
## race, 1 human + 3 computers, never saved). Built-ins are never renamed or
## deleted; « Modifier » duplicates them unless TrackLibrary.can_write_builtin().
## Route params: {"track_id": id} selects that track.

const Actions := preload("res://ui/screens/common/tracks_actions.gd")
const Detail := preload("res://ui/screens/common/tracks_detail.gd")
const NamePrompt := preload("res://ui/screens/common/tracks_name_prompt.gd")

var picker: TrackPicker
var detail: Detail
var new_button: KitButton
var edit_button: KitButton
var duplicate_button: KitButton
var rename_button: KitButton
var delete_button: KitButton
var try_button: KitButton
var _busy := false


func _build() -> void:
	set_header(Txt.Tracks.MENU_TRACKS, Txt.Tracks.MANAGER_EYEBROW)
	new_button = KitButton.make(Txt.Tracks.MANAGER_NEW, KitButton.Variant.SECONDARY, &"plus", "N")
	new_button.pressed.connect(create_track)
	header_actions.add_child(new_button)
	var cols := Ui.hbox(20)
	body.add_child(cols)
	var left := Ui.panel(&"", 12)
	left.custom_minimum_size = Vector2(440, 0)
	cols.add_child(left)
	picker = TrackPicker.new()
	picker.playable_only = false
	picker.track_selected.connect(func(_id: String) -> void: _refresh())
	picker.track_activated.connect(func(_id: String) -> void: edit_track())
	picker.create_requested.connect(create_track)
	left.add_child(picker)
	var right := Ui.vbox(14)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	detail = Detail.new()
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(detail)
	right.add_child(_actions_bar())
	picker.reload(str(route_params().get("track_id", "")))
	_refresh()


func _entered() -> void:
	picker.focus_selection.call_deferred()


func _actions_bar() -> Control:
	var bar := Ui.panel(&"Raised", 12)
	var rows := Ui.vbox(8)
	bar.add_child(rows)
	var top := Ui.hbox(10)
	rows.add_child(top)
	try_button = _action(top, Txt.Tracks.MANAGER_TRY, &"play", "E", try_track, KitButton.Variant.PRIMARY)
	try_button.tooltip_text = Txt.Tracks.MANAGER_TRY_TOOLTIP
	try_button.custom_minimum_size = Vector2(200, 46)
	edit_button = _action(top, Txt.Tracks.MANAGER_EDIT, &"settings", "Entrée", edit_track)
	edit_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bottom := Ui.hbox(10)
	rows.add_child(bottom)
	duplicate_button = _action(bottom, Txt.Tracks.MANAGER_DUPLICATE, &"deck", "D", duplicate_track)
	rename_button = _action(bottom, Txt.Tracks.MANAGER_RENAME, &"journal", "R", rename_track)
	bottom.add_child(Ui.spacer())
	delete_button = _action(bottom, Txt.Tracks.MANAGER_DELETE, &"cross", "S", delete_track, KitButton.Variant.DANGER)
	return bar


func _action(row: HBoxContainer, text: String, icon_name: StringName, key: String, cb: Callable,
		variant: KitButton.Variant = KitButton.Variant.SECONDARY) -> KitButton:
	var b := KitButton.make(text, variant, icon_name, key)
	b.pressed.connect(cb)
	row.add_child(b)
	return b


func selected() -> TrackInfo:
	return picker.selected_info()


## Re-reads the selection into the detail panel and the action buttons.
func _refresh() -> void:
	var info := selected()
	detail.show_info(info)
	try_button.set_disabled_reason(Actions.try_blocker(info))
	duplicate_button.set_disabled_reason("" if info != null else Txt.Tracks.MANAGER_NONE_SELECTED)
	rename_button.set_disabled_reason(Actions.rename_blocker(info))
	delete_button.set_disabled_reason(Actions.delete_blocker(info))
	edit_button.set_disabled_reason(Actions.edit_blocker(info))
	var copy := info != null and Actions.edit_mode(info) == "copy"
	edit_button.text = Txt.Tracks.MANAGER_EDIT_COPY if copy else Txt.Tracks.MANAGER_EDIT
	if edit_button.disabled_reason() == "":
		edit_button.tooltip_text = Txt.Tracks.MANAGER_EDIT_COPY_TOOLTIP if copy else ""
	new_button.set_disabled_reason("" if Actions.editor_available() else Txt.Tracks.MANAGER_NO_EDITOR)


## Re-reads the library, selecting [param track_id] (else keeps the selection).
func reload(track_id: String = "") -> void:
	picker.reload(track_id)
	_refresh()


# --- Actions -----------------------------------------------------------------------

## « Nouveau circuit »: the editor on a new track.
func create_track() -> void:
	if not Actions.editor_available():
		KitToast.show_on(self, Txt.Tracks.MANAGER_NO_EDITOR, &"warning")
		return
	_go(Actions.EDITOR_ROUTE, Actions.new_params())


## « Modifier » (or « Dupliquer pour modifier » on a read-only built-in).
func edit_track() -> void:
	var info := selected()
	if info == null or _busy:
		return
	var target := Actions.edit_target(info)
	if target.has("error"):
		KitToast.show_on(self, str(target["error"]), &"warning", 3.5)
		return
	_go(Actions.EDITOR_ROUTE, target["params"])


## « Dupliquer »: "<name> (copie)", selected.
func duplicate_track() -> String:
	var info := selected()
	if info == null:
		return ""
	var id := Actions.duplicate_track(info)
	if id == "":
		KitToast.show_on(self, Txt.Tracks.error(TrackLibrary.last_error), &"danger", 3.5)
		return ""
	reload(id)
	KitToast.show_on(self, Txt.Tracks.MANAGER_DUPLICATED.format({"name": selected().name}), &"success")
	return id


## « Renommer »: asks the name (player tracks only).
func rename_track() -> void:
	var info := selected()
	if info == null or _busy or Actions.rename_blocker(info) != "":
		return
	_busy = true
	var new_name: String = await NamePrompt.ask(self, Txt.Tracks.RENAME_TITLE, info.name, info.id)
	_busy = false
	if new_name != "" and is_inside_tree():
		apply_rename(info, new_name)


## Renames without the prompt; "" or the French error (also toasted).
func apply_rename(info: TrackInfo, new_name: String) -> String:
	var err := Actions.rename(info, new_name)
	if err != "":
		KitToast.show_on(self, err, &"danger", 3.5)
		return err
	reload(info.id)
	KitToast.show_on(self, Txt.Tracks.MANAGER_RENAMED.format({"name": new_name.strip_edges()}), &"success")
	return ""


## « Supprimer » (player tracks), after a confirmation.
func delete_track(confirm: bool = true) -> void:
	var info := selected()
	if info == null or _busy or Actions.delete_blocker(info) != "":
		return
	if confirm:
		_busy = true
		var ok: bool = await KitModal.confirm(self, Txt.Tracks.MANAGER_DELETE_TITLE,
				Txt.Tracks.MANAGER_DELETE_BODY.format({"name": info.name}), Txt.Tracks.MANAGER_DELETE, Txt.UI.CANCEL, true)
		_busy = false
		if not ok or not is_inside_tree():
			return
	var ids := picker.model.visible_ids()
	var next := ""
	var i := ids.find(info.id)
	if i >= 0 and ids.size() > 1:
		next = ids[i + 1] if i + 1 < ids.size() else ids[i - 1]
	var err := Actions.delete(info)
	if err != "":
		KitToast.show_on(self, err, &"danger", 3.5)
		return
	reload(next)
	KitToast.show_on(self, Txt.Tracks.MANAGER_DELETED.format({"name": info.name}), &"info")


## « Essayer »: quick local race on the selected track.
func try_track() -> void:
	var info := selected()
	if info == null or _busy or Router.is_busy():
		return
	var err := Actions.start_try(info, Settings.last_seats)
	if err != "":
		var text := Txt.Tracks.error(err) if Txt.Tracks.has_error(err) else Txt.reason(err)
		KitToast.show_on(self, text, &"danger", 4.0)
		return
	Router.go(Session.entry_route())


func _go(route: StringName, params: Dictionary) -> void:
	if not Router.is_busy():
		Router.go(route, params)
