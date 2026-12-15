extends GutTest

## Review fixes of the track layer: atomic writes, accent-folded sorting,
## the persistent summary index, TrackDocGuard limits as validator errors
## (playable implies network-safe), the scenery drawing budget, and resume
## on the embedded document only.

const MatchTrack := preload("res://session/match_track.gd")
const TrackIndex := preload("res://track/track_index.gd")
const SCRATCH := "user://test_track_limits"
const INDEX := "user://test_track_limits_index.cfg"


func before_each() -> void:
	_wipe()
	TrackLibrary.user_dir = SCRATCH
	TrackIndex.path = INDEX
	TrackLibrary.clear_cache()


func after_each() -> void:
	_wipe()
	TrackLibrary.user_dir = TrackLibrary.USER_DIR
	TrackIndex.path = "user://track_index.cfg"
	TrackLibrary.clear_cache()


func _wipe() -> void:
	if DirAccess.dir_exists_absolute(SCRATCH):
		for d in DirAccess.get_directories_at(SCRATCH):
			DirAccess.remove_absolute(SCRATCH.path_join(d))
		for f in DirAccess.get_files_at(SCRATCH):
			DirAccess.remove_absolute(SCRATCH.path_join(f))
		DirAccess.remove_absolute(SCRATCH)
	if FileAccess.file_exists(INDEX):
		DirAccess.remove_absolute(INDEX)


func _limoilou() -> Dictionary:
	return TrackLibrary.read_document("limoilou").duplicate(true)


func _keys(issues: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for i in issues:
		out.append(str(i["key"]))
	return out


func test_failed_write_keeps_the_previous_version() -> void:
	var id := TrackLibrary.save_user(_limoilou(), "Ma piste")
	var before := FileAccess.get_file_as_string(TrackLibrary.path_for(id))
	DirAccess.make_dir_absolute(TrackLibrary.path_for(id) + ".tmp")   # the temporary file cannot be created
	var data := _limoilou()
	data["start_heat"] = 5
	assert_eq(TrackLibrary.save_user(data, "Ma piste", id), "")
	assert_eq(TrackLibrary.last_error, "write_failed")
	assert_eq(FileAccess.get_file_as_string(TrackLibrary.path_for(id)), before, "never truncated")
	DirAccess.remove_absolute(TrackLibrary.path_for(id) + ".tmp")
	assert_eq(TrackLibrary.save_user(data, "Ma piste", id), id)
	assert_false(FileAccess.file_exists(TrackLibrary.path_for(id) + ".tmp"), "no temporary file left")
	assert_eq(TrackLibrary.load(id).start_heat, 5)


func test_temporary_files_are_not_listed() -> void:
	DirAccess.make_dir_recursive_absolute(SCRATCH)
	var f := FileAccess.open(SCRATCH.path_join("x.json.tmp"), FileAccess.WRITE)
	f.store_string("{")
	f.close()
	assert_true(TrackLibrary.list_user().is_empty())


func test_sort_folds_accents_with_id_tie_break() -> void:
	assert_eq(TrackLibrary.sort_key("  Épingle À Cheveux "), "epingle a cheveux")
	for n in ["Zut", "Écluse", "Anse", "Île"]:
		TrackLibrary.save_user(TrackDocument.create_default(n).to_dict(), n)
	var names: Array[String] = []
	for info in TrackLibrary.list_user():
		names.append(info.name)
	assert_eq(names, ["Anse", "Écluse", "Île", "Zut"] as Array[String])


func test_summaries_survive_a_restart_without_rebuilding_models() -> void:
	var id := TrackLibrary.save_user(_limoilou(), "Indexée")
	var first := TrackLibrary.info(id)
	TrackLibrary.list_user()   # flushes the index
	assert_true(FileAccess.file_exists(INDEX))
	TrackLibrary.clear_cache()   # a new launch
	var again := TrackLibrary.info(id)
	assert_null(TrackLibrary._cache[id]["model"], "summary read from the index, model not built")
	assert_eq(again.name, first.name)
	assert_eq(again.space_count, first.space_count)
	assert_eq(again.issues, first.issues)
	assert_ne(again.revision, first.revision)
	assert_not_null(TrackLibrary.load(id), "the model is still built on demand")


func test_guard_limits_are_validator_errors() -> void:
	var far := _limoilou()
	far["spline"]["points"][0]["x"] = TrackDocGuard.MAX_COORD * 2.0
	assert_has(_keys(TrackValidator.check(far)), "out_of_bounds")
	var crowd := _limoilou()
	for i in 30:
		(crowd["decorations"] as Array).append({"type": "bleachers", "position": [float(i) * 500.0, 4000.0],
				"seed": i, "rotation": 0.0, "scale": 1.0, "size": [480.0, 98.0]})
	assert_has(_keys(TrackValidator.check(crowd)), "crowd_too_large")
	assert_eq(TrackDocGuard.check(crowd), "doc_too_heavy")
	var stands := _limoilou()
	for i in TrackDocGuard.MAX_BLEACHERS + 1:
		(stands["decorations"] as Array).append({"type": "bleachers", "position": [float(i % 40) * 90.0, 3000.0 + floorf(i / 40.0) * 30.0],
				"seed": i, "rotation": 0.0, "scale": 1.0, "size": [28.0, 7.0]})
	assert_has(_keys(TrackValidator.check(stands)), "too_many_bleachers")
	for key in ["out_of_bounds", "crowd_too_large", "too_many_bleachers", "too_many_points", "network_unsafe"]:
		assert_ne(Txt.Tracks.issue({"key": key, "detail": {"max": 1}}), Txt.Tracks.issue({"key": "degenerate"}))


func test_a_playable_saved_track_always_passes_the_guard() -> void:
	var data := _limoilou()
	(data["decorations"] as Array).append({"type": "tree", "position": [99999.0, -99999.0], "seed": 3})
	var id := TrackLibrary.save_user(data, "Lointaine")
	var info := TrackLibrary.info(id)
	assert_true(info.playable, str(info.issues))
	assert_eq(TrackDocGuard.check(TrackLibrary.load(id).document), "", "scenery clamped inside the map")


func test_resume_uses_the_embedded_document_only() -> void:
	var data := _limoilou()
	data["segmentation"]["forced_space_count"] = 44
	var picked := MatchTrack.for_resume("limoilou", data)
	assert_eq(str(picked["error"]), "")
	assert_eq((picked["model"] as TrackModel).space_count(), 44, "the save's geometry, not the file's")
	var broken := MatchTrack.for_resume("limoilou", {"spline": "nope"})
	assert_eq(str(broken["error"]), "track", "never the file when the embedded document is unusable")
	assert_eq(str(MatchTrack.for_resume("limoilou", {})["error"]), "", "nothing embedded: the file")
