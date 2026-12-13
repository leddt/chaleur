extends GutTest

## Editor save flows on scratch folders: validation gating, new / existing
## player tracks, save as copy, built-in protection and the developer mode.

const IO := preload("res://ui/screens/track_editor/editor_io.gd")
const SpaceEdit := preload("res://ui/screens/track_editor/space_edit.gd")
const SCRATCH := "user://test_editor_io_tracks"
const SCRATCH_BUILTIN := "user://test_editor_io_builtin"

var host: Control


func before_each() -> void:
	_wipe(SCRATCH)
	_wipe(SCRATCH_BUILTIN)
	TrackLibrary.user_dir = SCRATCH
	TrackLibrary.builtin_writable_override = false
	TrackLibrary.clear_cache()
	host = Control.new()
	add_child_autofree(host)


func after_each() -> void:
	KitToast.clear_all(host)
	_wipe(SCRATCH)
	_wipe(SCRATCH_BUILTIN)
	TrackLibrary.user_dir = TrackLibrary.USER_DIR
	TrackLibrary.builtin_dir = TrackLibrary.BUILTIN_DIR
	TrackLibrary.builtin_writable_override = null
	TrackLibrary.clear_cache()


func _wipe(dir: String) -> void:
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))
		DirAccess.remove_absolute(dir)


func _issues(ed: TrackEditorDoc) -> Array[Dictionary]:
	var out := TrackValidator.check(ed.to_dict())
	var name_key := TrackLibrary.name_error(ed.doc.name, ed.track_id)
	if name_key != "":
		out.append(TrackValidator.issue(name_key, TrackValidator.ERROR))
	return out


func _playable_new(track_name: String) -> TrackEditorDoc:
	var ed := TrackEditorDoc.create_new(track_name)
	for s in [8, 22, 36]:
		SpaceEdit.toggle_corner(ed.doc, s, 4)
	return ed


func test_errors_block_saving_with_a_reason() -> void:
	var ed := TrackEditorDoc.create_new("Sans virage")
	var issues := _issues(ed)
	assert_true(TrackValidator.has_errors(issues), "no corner is an error")
	assert_string_contains(IO.save_block(ed, issues), Txt.Tracks.issue(TrackValidator.issue("no_corner", "error")))
	assert_false(IO.save(host, ed, issues))
	assert_true(ed.is_new())
	assert_eq(TrackLibrary.list_user().size(), 0, "nothing written")


func test_save_new_then_overwrite_same_id() -> void:
	var ed := _playable_new("Mon ovale")
	assert_eq(IO.save_block(ed, _issues(ed)), "")
	assert_true(IO.save(host, ed, _issues(ed)))
	assert_eq(ed.track_id, "user:mon_ovale")
	assert_false(ed.is_dirty())
	assert_true(FileAccess.file_exists(SCRATCH + "/mon_ovale.json"))
	ed.checkpoint()
	ed.doc.start_heat = 4
	ed.doc.name = "Mon ovale renommé"
	assert_true(IO.save(host, ed, _issues(ed)))
	assert_eq(ed.track_id, "user:mon_ovale", "same file, even after a rename")
	assert_eq(TrackLibrary.list_user().size(), 1)
	var reread := TrackEditorDoc.open("user:mon_ovale")
	assert_eq(reread.doc.start_heat, 4)
	assert_eq(reread.doc.name, "Mon ovale renommé")
	assert_eq(reread.to_dict(), ed.to_dict(), "what is saved is what was edited")
	assert_not_null(TrackLibrary.load("user:mon_ovale"), "raceable")


func test_name_taken_blocks_saving() -> void:
	var ed := _playable_new("Limoilou")
	var issues := _issues(ed)
	assert_eq(IO.save_block(ed, issues), Txt.Editor.FIX_FIRST % Txt.Tracks.error("name_taken"))
	assert_eq(IO.copy_block(issues), "", "a copy gets its own name")


func test_builtin_is_protected() -> void:
	var ed := TrackEditorDoc.open("limoilou")
	assert_true(ed.read_only)
	assert_eq(IO.save_block(ed, _issues(ed)), Txt.Editor.READ_ONLY_REASON)
	assert_false(IO.save(host, ed, _issues(ed)))
	assert_eq(TrackLibrary.list_user().size(), 0)


func test_duplicate_builtin_to_edit_it() -> void:
	var ed := TrackEditorDoc.open("limoilou")
	assert_true(IO.save_copy(host, ed, _issues(ed)))
	assert_true(ed.is_new(), "« Dupliquer pour modifier » writes nothing yet")
	assert_eq(ed.copy_of, "limoilou")
	assert_eq(ed.doc.name, "Limoilou (copie)")
	assert_false(ed.read_only, "the copy is editable")
	assert_true(ed.is_dirty())
	assert_eq(TrackLibrary.list_user().size(), 0)
	assert_true(ed.checkpoint())
	assert_true(IO.save(host, ed, _issues(ed)))
	assert_eq(ed.track_id, "user:limoilou_copie")
	assert_false(ed.is_dirty())
	var info := TrackLibrary.info("user:limoilou_copie")
	assert_false(info.is_builtin)
	assert_true(info.playable)


func test_developer_mode_saves_the_builtin_file() -> void:
	DirAccess.make_dir_recursive_absolute(SCRATCH_BUILTIN)
	DirAccess.copy_absolute(ProjectSettings.globalize_path("res://assets/tracks/orsainville.json"),
			ProjectSettings.globalize_path(SCRATCH_BUILTIN + "/orsainville.json"))
	TrackLibrary.builtin_dir = SCRATCH_BUILTIN
	TrackLibrary.builtin_writable_override = true
	TrackLibrary.clear_cache()
	var ed := TrackEditorDoc.open("orsainville")
	assert_false(ed.read_only)
	ed.checkpoint()
	ed.doc.default_laps = 3
	assert_true(IO.save(host, ed, _issues(ed)))
	assert_eq(ed.track_id, "orsainville")
	assert_eq(int(TrackLibrary.read_json(SCRATCH_BUILTIN + "/orsainville.json")["default_laps"]), 3)
	assert_eq(TrackLibrary.list_user().size(), 0, "no player copy")


func test_new_track_names_are_free() -> void:
	assert_eq(IO.new_track_name(), Txt.Tracks.NEW_TRACK_NAME)
	TrackLibrary.save_user(TrackDocument.create_default().to_dict(), Txt.Tracks.NEW_TRACK_NAME)
	assert_eq(IO.new_track_name(), Txt.Tracks.NEW_TRACK_NAME + " 2")


func test_try_seats_reuse_the_last_setup_or_default() -> void:
	var seats := IO.try_seats()
	if Settings.last_seats.is_empty():
		assert_eq(seats.size(), 3)
		assert_eq(seats[0].kind, SeatInfo.Kind.HUMAN)
		assert_eq(seats[1].kind, SeatInfo.Kind.BOT)
	else:
		assert_eq(seats.size(), Settings.last_seats.size())
