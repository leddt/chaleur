extends GutTest

## Adversarial review of the track-editor feature. Every test here pins a
## defect found in review: they FAIL until the matching fix lands.

const MatchTrack := preload("res://session/match_track.gd")
const SCRATCH := "user://test_review_track_editor"


func before_each() -> void:
	_wipe(SCRATCH)
	TrackLibrary.user_dir = SCRATCH
	TrackLibrary.builtin_writable_override = false
	TrackLibrary.clear_cache()
	TrackThumb.clear_cache()


func after_each() -> void:
	_wipe(SCRATCH)
	TrackLibrary.user_dir = TrackLibrary.USER_DIR
	TrackLibrary.builtin_writable_override = null
	TrackLibrary.clear_cache()
	TrackThumb.clear_cache()


func _wipe(dir: String) -> void:
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))
		DirAccess.remove_absolute(dir)


func _limoilou_copy() -> Dictionary:
	return TrackLibrary.read_document("limoilou").duplicate(true)


## Undo, then a plain click on a point (begin_gesture + end_gesture with no
## movement) must not throw the redo history away.
func test_click_that_moves_nothing_keeps_redo() -> void:
	var id := TrackLibrary.save_user(_limoilou_copy(), "Review redo")
	var ed := TrackEditorDoc.open(id)
	assert_true(ed.checkpoint())
	ed.doc.start_heat = 4
	ed.notify(TrackEditorDoc.META)
	assert_true(ed.undo())
	assert_true(ed.can_redo())
	assert_true(ed.begin_gesture(), "press on a point (selection click)")
	ed.end_gesture(TrackEditorDoc.GEOMETRY)
	assert_true(ed.can_redo(), "a selection click must not clear redo")


## A track the editor lets the player save, and that Session accepts for a
## local / hosted race, must also pass TrackDocGuard: otherwise every online
## client fails to join with "track", the host's own lobby preview is empty,
## and resume of a save silently falls back to the (possibly edited) file.
func test_saved_playable_track_passes_the_network_guard_far_decor() -> void:
	var data := _limoilou_copy()
	(data["decorations"] as Array).append({"type": "tree", "position": [25000.0, 0.0], "seed": 1,
			"rotation": 0.0, "scale": 1.0})
	var id := TrackLibrary.save_user(data, "Review far tree")
	assert_ne(id, "", "the store accepts it")
	var picked := MatchTrack.for_start(id)
	assert_eq(str(picked["error"]), "", "Session would start / host it")
	var model: TrackModel = picked["model"]
	assert_not_null(TrackLibrary.from_remote(model.document, id),
			"clients refuse the host's track (TrackDocGuard: coordinate > MAX_COORD)")


func test_saved_playable_track_passes_the_network_guard_many_trees() -> void:
	var data := _limoilou_copy()
	var decor: Array = data["decorations"]
	for i in 2500:
		decor.append({"type": "tree", "position": [float(i % 50) * 30.0, float(i / 50) * 30.0 + 3000.0],
				"seed": i, "rotation": 0.5, "scale": 1.0})
	var id := TrackLibrary.save_user(data, "Review forest")
	assert_ne(id, "")
	var model := TrackLibrary.load(id)
	assert_not_null(model)
	assert_eq(TrackDocGuard.check(model.document), "",
			"doc_too_large: MAX_BYTES binds long before MAX_DECORATIONS (3000)")


## The thumbnail cache is keyed on id + mtime (whole seconds): two saves in
## the same second leave the picker showing the old shape.
func test_thumbnail_follows_a_resave_in_the_same_second() -> void:
	for attempt in 3:
		var data := _limoilou_copy()
		var id := TrackLibrary.save_user(data, "Review thumb %d" % attempt)
		var thumb := TrackThumb.new()
		add_child_autofree(thumb)
		thumb.set_info(TrackLibrary.info(id))
		var before_mtime := TrackLibrary.info(id).modified
		var pts: Array = data["spline"]["points"]
		(pts[0] as Dictionary)["x"] = float(pts[0]["x"]) - 900.0
		assert_ne(TrackLibrary.save_user(data, "Review thumb %d" % attempt, id), "")
		var info := TrackLibrary.info(id)
		if info.modified != before_mtime:
			continue # crossed a second boundary: retry so the test is deterministic
		thumb.set_info(info)
		var fresh := TrackThumb.shape_of(TrackLibrary.load(id))
		assert_eq(thumb._shape["road"], fresh["road"], "thumbnail still shows the old outline")
		return
	pending("could not get two saves in one second")
