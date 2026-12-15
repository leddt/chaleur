extends GutTest
## Review fixes of the track pickers and preparation screens: type-to-search
## in the picker dialog (not in the manager, whose letters are shortcuts),
## the setup screen explaining a requested draft / missing track, thumbnails
## following every save, and track names without listing the library.

const SetupScene := preload("res://ui/screens/setup.tscn")
const SaveStore := preload("res://session/save_store.gd")
const Ui := preload("res://ui/screens/common/ui_bits.gd")
const SCRATCH := "user://test_tracks_review_fixes"

var _nodes: Array[Node] = []


func before_each() -> void:
	_wipe()
	TrackLibrary.user_dir = SCRATCH
	TrackLibrary.clear_cache()
	TrackThumb.clear_cache()


func after_each() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()
	KitToast.clear_all(get_tree().root)
	await wait_physics_frames(2)
	TrackLibrary.user_dir = TrackLibrary.USER_DIR
	TrackLibrary.clear_cache()
	_wipe()


func _wipe() -> void:
	if DirAccess.dir_exists_absolute(SCRATCH):
		for f in DirAccess.get_files_at(SCRATCH):
			DirAccess.remove_absolute(SCRATCH.path_join(f))
		DirAccess.remove_absolute(SCRATCH)


func _tracks(n: int) -> void:
	for i in n:
		var track_name := "Piste %02d" % i if i != 3 else "Lévis"
		var data := TrackLibrary.read_document("limoilou").duplicate(true)
		assert_ne(TrackLibrary.save_user(data, track_name), "")


func _letter(target: Control, ch: String) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = OS.find_keycode_from_string(ch.to_upper())
	e.unicode = ch.unicode_at(0)
	target.gui_input.emit(e)


func _toast_texts() -> Array[String]:
	var out: Array[String] = []
	for n in get_tree().root.find_children("*", "Label", true, false):
		if n.get_parent() != null and _has_toast_ancestor(n):
			out.append((n as Label).text)
	return out


func _has_toast_ancestor(n: Node) -> bool:
	while n != null:
		if n is KitToast:
			return true
		n = n.get_parent()
	return false


func test_typing_on_a_dialog_row_searches() -> void:
	_tracks(8)
	var dialog := TrackPickerDialog.open(self, "limoilou")
	_nodes.append(dialog)
	await wait_physics_frames(2)
	assert_true(dialog.picker.search.visible)
	var row: Control = dialog.picker.row_of("limoilou")
	for ch in "lev":
		_letter(row if not dialog.picker.search.has_focus() else dialog.picker.search, ch)
	await wait_physics_frames(1)
	assert_eq(dialog.picker.search.text.substr(0, 1), "l", "the first letter starts the search")
	assert_true(dialog.picker.search.has_focus())
	assert_true(dialog.picker.model.is_filtered(), "the list is filtered at once")
	dialog.picker.search.text = "lev"
	dialog.picker.search.text_changed.emit("lev")
	assert_eq(dialog.picker.model.visible_ids(), ["user:levis"] as Array[String])
	dialog.close()


func test_manager_rows_keep_their_letter_shortcuts() -> void:
	_tracks(8)
	var picker := TrackPicker.new()
	picker.playable_only = false
	add_child(picker)
	_nodes.append(picker)
	picker.reload("limoilou")
	_letter(picker.row_of("limoilou"), "n")
	assert_eq(picker.search.text, "", "type-to-search is off in « Circuits »")


func test_setup_explains_a_requested_draft() -> void:
	var data := TrackDocument.create_default("Brouillon").to_dict()
	var draft := TrackLibrary.save_user(data, "Brouillon")
	assert_false(TrackLibrary.info(draft).playable)
	var store: RefCounted = Session.save_store
	Session.save_store = SaveStore.new("user://test_saves/review_fixes.json")
	Router._params = {"track_id": draft}
	var screen := SetupScene.instantiate()
	add_child(screen)
	_nodes.append(screen)
	await wait_physics_frames(3)
	assert_ne(screen.model.track_id, draft)
	assert_has(_toast_texts(), Txt.Tracks.error("track_unplayable"))
	Router._params = {}
	Session.save_store = store


func test_thumbnail_follows_every_save() -> void:
	var data := TrackLibrary.read_document("limoilou").duplicate(true)
	var id := TrackLibrary.save_user(data, "Vignette")
	var thumb := TrackThumb.new()
	add_child_autofree(thumb)
	thumb.set_info(TrackLibrary.info(id))
	var first: PackedVector2Array = thumb._shape["road"]
	(data["spline"]["points"][0] as Dictionary)["x"] = float(data["spline"]["points"][0]["x"]) - 900.0
	assert_ne(TrackLibrary.save_user(data, "Vignette", id), "")
	thumb.set_info(TrackLibrary.info(id))
	assert_ne(thumb._shape["road"], first)
	for i in TrackThumb.MAX_CACHED + 10:
		thumb.set_model(TrackLibrary.load(id), "k%d" % i)
	assert_eq(TrackThumb.cache_size(), TrackThumb.MAX_CACHED, "bounded cache")


func test_track_name_without_listing() -> void:
	var id := TrackLibrary.save_user(TrackLibrary.read_document("limoilou"), "Nommée")
	assert_eq(Ui.track_name(id), "Nommée")
	assert_eq(Ui.track_name("user:absent"), "user:absent")
	assert_eq(Txt.reason("track_missing"), Txt.Tracks.error("track_missing"))
	assert_eq(Txt.reason("track_unplayable"), Txt.Tracks.error("track_unplayable"))
	assert_eq(Txt.Net.error("track_unplayable"), Txt.Tracks.error("track_unplayable"))
