extends GutTest

## TrackEditorDoc: open / new, undo / redo snapshots, gestures, dirty state,
## built-in protection, and that edited documents stay v1 documents.

const SCRATCH := "user://test_editor_doc_tracks"


func before_each() -> void:
	_wipe(SCRATCH)
	TrackLibrary.user_dir = SCRATCH
	TrackLibrary.builtin_writable_override = false
	TrackLibrary.clear_cache()


func after_each() -> void:
	_wipe(SCRATCH)
	TrackLibrary.user_dir = TrackLibrary.USER_DIR
	TrackLibrary.builtin_writable_override = null
	TrackLibrary.clear_cache()


func _wipe(dir: String) -> void:
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))
		DirAccess.remove_absolute(dir)


func test_new_track_is_unsaved_and_editable() -> void:
	var ed := TrackEditorDoc.create_new("Ma piste")
	assert_true(ed.is_new())
	assert_false(ed.read_only)
	assert_true(ed.is_dirty(), "a never-saved track always counts as unsaved")
	assert_eq(ed.doc.name, "Ma piste")
	assert_eq(ed.doc.spline.point_count(), 4)


func test_builtin_opens_read_only_for_players() -> void:
	var ed := TrackEditorDoc.open("limoilou")
	assert_not_null(ed)
	assert_true(ed.is_builtin())
	assert_true(ed.read_only)
	assert_false(ed.is_dirty())
	assert_false(ed.checkpoint(), "read-only refuses every edit")
	assert_false(ed.begin_gesture())
	assert_false(ed.can_undo())


func test_builtin_is_editable_from_the_sources() -> void:
	TrackLibrary.builtin_writable_override = true
	var ed := TrackEditorDoc.open("orsainville")
	assert_false(ed.read_only)
	assert_true(ed.checkpoint())


func test_open_missing_or_bad_id_returns_null() -> void:
	assert_null(TrackEditorDoc.open("user:nope"))
	assert_null(TrackEditorDoc.open("../../etc/passwd"))


func test_untouched_builtin_round_trips_exactly() -> void:
	for id in ["limoilou", "orsainville"]:
		var ed := TrackEditorDoc.open(id)
		var original: Variant = JSON.parse_string(JSON.stringify(TrackLibrary.read_document(id)))
		var written: Variant = JSON.parse_string(JSON.stringify(ed.to_dict()))
		assert_eq(written, original, "%s: v1 document unchanged by the editor" % id)


func test_undo_redo_restore_snapshots() -> void:
	var ed := _user_doc()
	var before := ed.to_dict()
	assert_true(ed.checkpoint())
	ed.doc.start_heat = 9
	ed.notify(TrackEditorDoc.META)
	assert_true(ed.checkpoint())
	ed.doc.spline.get_point(0).position += Vector2(40, 0)
	ed.notify(TrackEditorDoc.GEOMETRY)
	var after := ed.to_dict()
	assert_true(ed.undo())
	assert_eq(ed.doc.start_heat, 9)
	assert_true(ed.undo())
	assert_eq(ed.to_dict(), before)
	assert_false(ed.is_dirty(), "back to the saved state")
	assert_false(ed.undo(), "nothing left")
	assert_true(ed.redo())
	assert_true(ed.redo())
	assert_eq(ed.to_dict(), after)
	assert_false(ed.redo())


func test_new_edit_clears_redo() -> void:
	var ed := _user_doc()
	ed.checkpoint()
	ed.doc.start_heat = 1
	ed.undo()
	assert_true(ed.can_redo())
	ed.checkpoint()
	ed.doc.start_stress = 0
	assert_false(ed.can_redo())


func test_tagged_edits_coalesce_into_one_step() -> void:
	var ed := _user_doc()
	for text in ["L", "Li", "Lim"]:
		ed.checkpoint(&"name")
		ed.doc.name = text
	ed.undo()
	assert_eq(ed.doc.name, "Copie", "typing a name is one undo step")
	assert_false(ed.can_undo())


func test_gesture_is_one_step_and_dropped_when_nothing_moved() -> void:
	var ed := _user_doc()
	assert_true(ed.begin_gesture())
	assert_true(ed.in_gesture())
	ed.end_gesture(TrackEditorDoc.GEOMETRY)
	assert_false(ed.can_undo(), "a click that moved nothing leaves no undo step")
	assert_true(ed.begin_gesture())
	for i in 5:
		ed.doc.spline.get_point(1).position += Vector2(3, 1)
		ed.notify(TrackEditorDoc.GEOMETRY)
	ed.end_gesture(TrackEditorDoc.GEOMETRY)
	assert_true(ed.undo())
	assert_false(ed.can_undo(), "one drag = one undo step")


func test_changed_signal_kinds() -> void:
	var ed := _user_doc()
	watch_signals(ed)
	ed.checkpoint()
	ed.doc.start_heat = 2
	ed.notify(TrackEditorDoc.META)
	assert_signal_emitted_with_parameters(ed, "changed", [TrackEditorDoc.META])
	ed.undo()
	assert_signal_emitted_with_parameters(ed, "changed", [TrackEditorDoc.ALL])


func test_history_is_bounded() -> void:
	var ed := _user_doc()
	for i in TrackEditorDoc.MAX_HISTORY + 20:
		ed.checkpoint()
		ed.doc.start_heat = i % 12
	var steps := 0
	while ed.undo():
		steps += 1
	assert_eq(steps, TrackEditorDoc.MAX_HISTORY)


func test_dirty_follows_saved_state() -> void:
	var ed := _user_doc()
	assert_false(ed.is_dirty())
	ed.checkpoint()
	ed.doc.default_laps = 4
	assert_true(ed.is_dirty())
	ed.mark_saved()
	assert_false(ed.is_dirty())


func _user_doc() -> TrackEditorDoc:
	var id := TrackLibrary.duplicate_track("limoilou", "Copie")
	assert_eq(id, "user:copie")
	var ed := TrackEditorDoc.open(id)
	assert_false(ed.read_only)
	return ed
