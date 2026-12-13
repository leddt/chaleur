extends GutTest
## « Circuits » track manager: listing with both kinds, actions allowed per
## kind, duplicate / rename / delete on a scratch user folder (never the real
## user://tracks), « Dupliquer pour modifier » on read-only built-ins, the
## validation report and the « Essayer » quick race (never saved).

const SaveStore := preload("res://session/save_store.gd")
const Actions := preload("res://ui/screens/common/tracks_actions.gd")
const Scene := preload("res://ui/screens/tracks.tscn")
const SCRATCH := "user://test_tracks_screen"

var _screen: Node
var _store: RefCounted
var _changer: Callable
var _fade := 0.0
var _routes: Array[StringName] = []


func before_each() -> void:
	_wipe()
	TrackLibrary.user_dir = SCRATCH
	TrackLibrary.builtin_writable_override = false
	TrackLibrary.clear_cache()
	Actions.editor_available_override = true
	_store = Session.save_store
	Session.save_store = SaveStore.new("user://test_saves/tracks_screen.json")
	Session.save_store.delete()
	_routes.clear()
	_changer = Router.scene_changer
	_fade = Router.transition_seconds
	Router.transition_seconds = 0.0
	Router.scene_changer = func(_s: PackedScene) -> Error:
		_routes.append(Router.current_route)
		return OK


func after_each() -> void:
	if is_instance_valid(_screen):
		_screen.queue_free()
	Session.end_match()
	Session.save_store.delete()
	Session.save_store = _store
	Router.scene_changer = _changer
	Router.transition_seconds = _fade
	Actions.editor_available_override = null
	TrackLibrary.builtin_writable_override = null
	TrackLibrary.user_dir = TrackLibrary.USER_DIR
	TrackLibrary.clear_cache()
	_wipe()
	await wait_physics_frames(2)


func _wipe() -> void:
	if DirAccess.dir_exists_absolute(SCRATCH):
		for f in DirAccess.get_files_at(SCRATCH):
			DirAccess.remove_absolute("%s/%s" % [SCRATCH, f])
		DirAccess.remove_absolute(SCRATCH)


func _open(params: Dictionary = {}) -> Node:
	Router._params = params
	_screen = Scene.instantiate()
	add_child(_screen)
	await wait_physics_frames(2)
	return _screen


func test_lists_builtins_and_user_tracks_including_drafts() -> void:
	var copy := TrackLibrary.duplicate_track("limoilou", "Ma Limoilou")
	var draft := TrackLibrary.save_user(TrackDocument.create_default().to_dict(), "Brouillon")
	var screen := await _open({"track_id": draft})
	assert_eq(screen.picker.row_count(), 4, "the manager also lists unplayable drafts")
	assert_not_null(screen.picker.row_of(copy))
	assert_eq(screen.selected().id, draft)
	assert_eq(screen.try_button.disabled_reason(), Txt.Tracks.UNPLAYABLE_TOOLTIP)
	assert_eq(screen.detail.name_label.text, "Brouillon")
	var report := _labels(screen.detail.issues_box)
	assert_true(report.any(func(t: String) -> bool: return t.contains(Txt.Tracks.issue({"key": "no_corner"}))))
	screen.picker.select(copy, true)
	assert_eq(screen.try_button.disabled_reason(), "")
	assert_eq(_labels(screen.detail.issues_box), [Txt.Tracks.MANAGER_STATUS_OK])


func test_builtins_are_read_only_for_players() -> void:
	var screen := await _open({"track_id": "limoilou"})
	assert_eq(screen.selected().id, "limoilou")
	assert_eq(screen.rename_button.disabled_reason(), Txt.Tracks.error("builtin_readonly"))
	assert_eq(screen.delete_button.disabled_reason(), Txt.Tracks.MANAGER_BUILTIN_DELETE)
	assert_eq(screen.edit_button.text, Txt.Tracks.MANAGER_EDIT_COPY)
	assert_eq(Actions.delete(screen.selected()), Txt.Tracks.MANAGER_BUILTIN_DELETE)
	assert_true(FileAccess.file_exists("res://assets/tracks/limoilou.json"))
	TrackLibrary.builtin_writable_override = true
	screen.reload()
	assert_eq(screen.edit_button.text, Txt.Tracks.MANAGER_EDIT, "sources: built-ins edited in place")


func test_edit_targets() -> void:
	var lim := TrackLibrary.info("limoilou")
	var target := Actions.edit_target(lim)
	assert_eq(target["params"], {"copy_of": "limoilou", "name": "Limoilou (copie)"})
	assert_true(TrackLibrary.list_user().is_empty(), "nothing written before the player saves")
	var ed := TrackEditorDoc.open_copy("limoilou", "Limoilou (copie)")
	assert_true(ed.is_new() and ed.is_dirty() and not ed.read_only)
	assert_eq(ed.copy_of, "limoilou")
	var copy := TrackLibrary.save_user(ed.to_dict(), ed.doc.name)
	assert_eq(copy, "user:limoilou_copie")
	assert_eq(Actions.edit_target(TrackLibrary.info(copy))["params"], {"track_id": copy})
	TrackLibrary.builtin_writable_override = true
	assert_eq(Actions.edit_target(lim)["params"], {"track_id": "limoilou"})
	Actions.editor_available_override = false
	assert_eq(Actions.edit_target(lim)["error"], Txt.Tracks.MANAGER_NO_EDITOR)
	assert_eq(Actions.new_params(), {"new": true})


func test_duplicate_rename_delete() -> void:
	var screen := await _open({"track_id": "orsainville"})
	var id: String = screen.duplicate_track()
	assert_eq(id, "user:orsainville_copie")
	assert_eq(screen.selected().id, id)
	assert_false(screen.selected().is_builtin)
	screen.picker.select("orsainville", true)
	assert_eq(screen.duplicate_track(), "user:orsainville_copie_2")
	assert_eq(TrackLibrary.info("user:orsainville_copie_2").name, "Orsainville (copie 2)")
	screen.picker.select(id, true)
	assert_eq(screen.rename_button.disabled_reason(), "")
	assert_eq(screen.apply_rename(screen.selected(), "Orsainville (copie 2)"), Txt.Tracks.error("name_taken"))
	assert_eq(screen.apply_rename(screen.selected(), "  Orsainville de nuit "), "")
	assert_eq(screen.selected().id, id, "renaming keeps the id")
	assert_eq(screen.selected().name, "Orsainville de nuit")
	await screen.delete_track(false)
	assert_false(FileAccess.file_exists(TrackLibrary.path_for(id)))
	assert_eq(screen.selected().id, "user:orsainville_copie_2", "the selection moves to a neighbour")
	assert_eq(screen.picker.row_count(), 3)


func test_rename_prompt_validates_live() -> void:
	var id := TrackLibrary.duplicate_track("limoilou", "Piste A")
	var prompt := preload("res://ui/screens/common/tracks_name_prompt.gd").open(self, Txt.Tracks.RENAME_TITLE, "Piste A", id)
	await wait_physics_frames(1)
	assert_eq(prompt.current_error(), "")
	prompt.edit.text = "limoilou"
	prompt.edit.text_changed.emit(prompt.edit.text)
	assert_eq(prompt.error_label.text, Txt.Tracks.error("name_taken"))
	assert_eq(prompt.ok_button.disabled_reason(), Txt.Tracks.error("name_taken"))
	prompt.edit.text = "   "
	prompt.edit.text_changed.emit(prompt.edit.text)
	assert_eq(prompt.current_error(), Txt.Tracks.error("name_empty"))
	watch_signals(prompt)
	prompt.edit.text = " Piste B "
	prompt.submit()
	assert_signal_emitted_with_parameters(prompt, "decided", ["Piste B"])
	await wait_seconds(0.3)


func test_try_starts_a_throwaway_race() -> void:
	var copy := TrackLibrary.duplicate_track("limoilou", "Essai")
	var screen := await _open({"track_id": copy})
	screen.try_track()
	await wait_physics_frames(2)
	assert_true(Session.has_match())
	assert_eq(Session.track_id, copy)
	assert_eq(Session.track_name(), "Essai")
	assert_false(Session.track_is_builtin())
	assert_eq(Session.seats.size(), 4)
	assert_eq(Session.seat(0).kind, SeatInfo.Kind.HUMAN)
	for p in range(1, 4):
		assert_eq(Session.seat(p).kind, SeatInfo.Kind.BOT)
	assert_false(Session.has_save(), "Essayer never writes the save")
	assert_eq(Router.current_route, Session.entry_route())


func test_try_model_keeps_the_player_identity() -> void:
	var m := Actions.try_model(TrackLibrary.info("orsainville"),
			[{"name": "Max", "color_index": 2, "kind": "bot"}, {"name": "Zoé", "color_index": 4, "kind": "human"}])
	assert_eq(m.seats.size(), 1 + Actions.TRY_BOTS)
	assert_eq(str(m.seats[0]["name"]), "Zoé")
	assert_eq(int(m.seats[0]["color_index"]), 4)
	assert_eq(m.human_count(), 1)
	assert_eq(m.validate(), "")
	assert_eq(m.track_id, "orsainville")


func test_editor_missing_disables_creation() -> void:
	Actions.editor_available_override = false
	var screen := await _open()
	assert_eq(screen.new_button.disabled_reason(), Txt.Tracks.MANAGER_NO_EDITOR)
	assert_eq(screen.edit_button.disabled_reason(), Txt.Tracks.MANAGER_NO_EDITOR)
	screen.create_track()
	assert_eq(_routes, [] as Array[StringName])


func test_main_menu_has_a_tracks_entry() -> void:
	var menu := (load("res://ui/screens/main_menu.tscn") as PackedScene).instantiate()
	add_child_autofree(menu)
	await wait_physics_frames(2)
	var texts: Array = menu.get(&"buttons").map(func(b: KitButton) -> String: return b.text)
	assert_has(texts, Txt.Tracks.MENU_TRACKS)
	assert_true(Router.scene_path(&"tracks") != "" and Router.can_go(&"tracks"))
	assert_eq(Router.scene_path(&"track_editor"), "res://ui/screens/track_editor.tscn")


func _labels(root: Node) -> Array:
	var out: Array = []
	for n in root.find_children("*", "Label", true, false):
		if not (n as Label).is_queued_for_deletion():
			out.append((n as Label).text)
	return out
