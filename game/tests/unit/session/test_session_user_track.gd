extends GutTest
## Races on a player track ("user:…"): the save embeds the document, resume
## survives an edited or deleted file, legacy saves without the document get
## "track_missing", unplayable tracks are refused.

const F := preload("res://tests/unit/session/session_fixture.gd")
const SCRATCH := "user://test_tracks_session"

var _id := ""


func before_each() -> void:
	_wipe()
	TrackLibrary.user_dir = SCRATCH
	TrackLibrary.builtin_writable_override = false   # a player's build (tests run with the editor feature)
	TrackLibrary.clear_cache()
	_id = TrackLibrary.save_user(TrackLibrary.read_document("orsainville"), "Ma piste")
	assert_eq(_id, "user:ma_piste", TrackLibrary.last_error)


func after_each() -> void:
	F.SaveStore.new(F.SAVE_PATH).delete()
	_wipe()
	TrackLibrary.user_dir = TrackLibrary.USER_DIR
	TrackLibrary.builtin_writable_override = null
	TrackLibrary.clear_cache()


func _wipe() -> void:
	if DirAccess.dir_exists_absolute(SCRATCH):
		for f in DirAccess.get_files_at(SCRATCH):
			DirAccess.remove_absolute("%s/%s" % [SCRATCH, f])
		DirAccess.remove_absolute(SCRATCH)


func _saved_race() -> Node:
	var s := F.make_session(self)
	assert_true(s.start_local(F.config(1, 21), _id, F.hotseat()), s.last_error)
	F.drive(s, 40)
	assert_true(s.is_active())
	assert_eq(s.track_name(), "Ma piste")
	assert_false(s.track_is_builtin())
	s.end_match()
	return s


func test_save_embeds_the_player_track() -> void:
	_saved_race()
	var raw := JSON.parse_string(FileAccess.get_file_as_string(F.SAVE_PATH)) as Dictionary
	assert_eq(raw["track_id"], _id)
	assert_true(raw["track_doc"] is Dictionary)
	assert_eq(raw["track_doc"]["name"], "Ma piste")
	var summary: Dictionary = F.make_session(self, false).save_summary()
	assert_eq(summary["track_name"], "Ma piste")
	assert_false(summary["track_builtin"])


func test_builtin_saves_do_not_embed() -> void:
	var s := F.make_session(self)
	assert_true(s.start_local(F.config(1, 21), F.TRACK, F.hotseat()))
	var raw := JSON.parse_string(FileAccess.get_file_as_string(F.SAVE_PATH)) as Dictionary
	assert_false(raw.has("track_doc"))
	assert_eq(s.save_summary()["track_name"], "Limoilou")
	assert_true(s.save_summary()["track_builtin"])


## Developer build (built-ins editable in place): the built-in's document is
## embedded, so an old save resumes on the geometry it was played on.
func test_developer_builtin_saves_embed() -> void:
	TrackLibrary.builtin_writable_override = true
	var s := F.make_session(self)
	assert_true(s.start_local(F.config(1, 21), F.TRACK, F.hotseat()))
	var raw := JSON.parse_string(FileAccess.get_file_as_string(F.SAVE_PATH)) as Dictionary
	assert_true(raw.has("track_doc"))
	var b := F.make_session(self, false)
	assert_true(b.resume(), b.last_error)
	assert_eq(b.track_model().document, s.track_model().document)


func test_resume_with_the_file_present_and_edited() -> void:
	_saved_race()
	# Edit the file after the save: the race keeps the geometry it was played on.
	var doc := TrackDocument.parse(TrackLibrary.read_document(_id))
	doc.seg_params.forced_space_count = 40
	TrackLibrary.save_user(doc.to_dict(), "Ma piste", _id)
	var b := F.make_session(self, false)
	assert_true(b.resume(), b.last_error)
	assert_eq(b.track_model().space_count(), 60)
	F.drive(b)
	assert_true(b.is_finished())


func test_resume_after_the_file_was_deleted() -> void:
	_saved_race()
	assert_true(TrackLibrary.delete_user(_id))
	var b := F.make_session(self, false)
	assert_true(b.resume(), b.last_error)
	assert_eq(b.track_name(), "Ma piste")
	assert_true(b.restart(5), "restart keeps the embedded track")


func _strip_embedded_doc() -> void:
	var raw := JSON.parse_string(FileAccess.get_file_as_string(F.SAVE_PATH)) as Dictionary
	raw.erase("track_doc")
	F.SaveStore.new(F.SAVE_PATH).write(raw)


func test_legacy_save_without_document_uses_the_file() -> void:
	_saved_race()
	_strip_embedded_doc()
	var b := F.make_session(self, false)
	assert_true(b.resume(), b.last_error)
	assert_eq(b.track_name(), "Ma piste")


func test_legacy_save_without_document_and_no_file() -> void:
	_saved_race()
	_strip_embedded_doc()
	assert_true(TrackLibrary.delete_user(_id))
	var b := F.make_session(self, false)
	assert_false(b.resume())
	assert_eq(b.last_error, "track_missing")
	assert_true(b.has_save(), "the save is kept (the file may come back)")
	assert_eq(b.save_summary()["track_name"], _id, "no name left: the id")


func test_unplayable_track_is_refused() -> void:
	var data := TrackLibrary.read_document(_id)
	data["corners"] = []
	var bad := TrackLibrary.save_user(data, "Sans virage")
	assert_ne(bad, "")
	assert_false(TrackLibrary.info(bad).playable)
	assert_false(TrackLibrary.list(true).any(func(t: TrackInfo) -> bool: return t.id == bad))
	var s := F.make_session(self)
	assert_false(s.start_local(F.config(1, 3), bad, F.bots(2)))
	assert_eq(s.last_error, "track_unplayable")
	assert_false(s.start_local(F.config(1, 3), "user:nope", F.bots(2)))
	assert_eq(s.last_error, "track")
