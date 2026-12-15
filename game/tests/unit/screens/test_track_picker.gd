extends GutTest
## TrackPicker kit component: the pure model (groups, accent-insensitive
## search, keyboard moves), the widget on long lists (rows, search field,
## empty « Mes circuits » state), thumbnails and the picker dialog.
## Player tracks live in a scratch folder (never the real user://tracks).

const Model := preload("res://ui/kit/track_picker_model.gd")
const SCRATCH := "user://test_tracks_picker"


func before_each() -> void:
	_wipe()
	TrackLibrary.user_dir = SCRATCH
	TrackLibrary.clear_cache()


func after_each() -> void:
	_wipe()
	TrackLibrary.user_dir = TrackLibrary.USER_DIR
	TrackLibrary.clear_cache()


func _wipe() -> void:
	if DirAccess.dir_exists_absolute(SCRATCH):
		for f in DirAccess.get_files_at(SCRATCH):
			DirAccess.remove_absolute("%s/%s" % [SCRATCH, f])
		DirAccess.remove_absolute(SCRATCH)


static func _info(id: String, track_name: String, builtin: bool, playable: bool = true) -> TrackInfo:
	var t := TrackInfo.new()
	t.id = id
	t.name = track_name
	t.is_builtin = builtin
	t.playable = playable
	t.space_count = 40
	t.corner_count = 3
	t.default_laps = 2
	return t


## [param users] player tracks after the two built-ins.
static func _many(users: int) -> Array[TrackInfo]:
	var out: Array[TrackInfo] = [_info("limoilou", "Limoilou", true), _info("orsainville", "Orsainville", true)]
	for i in users:
		out.append(_info("user:p%02d" % i, "Piste %02d" % i, false))
	return out


func test_model_groups_and_order() -> void:
	var m := Model.new()
	m.set_tracks(_many(3))
	assert_eq(m.group(true).size(), 2)
	assert_eq(m.group(false).size(), 3)
	assert_eq(m.visible_ids(), ["limoilou", "orsainville", "user:p00", "user:p01", "user:p02"] as Array[String])
	assert_true(m.has_user_tracks())
	m.set_tracks(_many(0))
	assert_false(m.has_user_tracks())


func test_model_search_folds_case_and_accents() -> void:
	var m := Model.new()
	var infos := _many(0)
	infos.append(_info("user:cote", "Côte-Nord", false))
	m.set_tracks(infos)
	m.set_filter("COTE n")
	assert_eq(m.visible_ids(), ["user:cote"] as Array[String])
	m.set_filter("  ")
	assert_false(m.is_filtered())
	assert_eq(m.visible().size(), 3)
	m.set_filter("zzz")
	assert_true(m.visible().is_empty())
	assert_eq(Model.fold("Été 2-Rivières !"), "ete2rivieres")


func test_model_moves_are_clamped_and_follow_the_filter() -> void:
	var m := Model.new()
	m.set_tracks(_many(4))
	assert_eq(m.move(1), "limoilou")
	assert_eq(m.move(-1), "limoilou")
	assert_eq(m.move(3), "user:p01")
	assert_eq(m.move(99), "user:p03")
	assert_false(m.select("nope"))
	assert_eq(m.selected_id, "user:p03")
	m.set_filter("orsain")
	assert_eq(m.ensure_visible_selection(), "orsainville")
	m.set_tracks(_many(0))
	assert_eq(m.selected_id, "orsainville")


func test_search_field_only_for_long_lists() -> void:
	var m := Model.new()
	m.set_tracks(_many(Model.SEARCH_THRESHOLD - 3))
	assert_false(m.needs_search())
	m.set_tracks(_many(Model.SEARCH_THRESHOLD))
	assert_true(m.needs_search())


func test_picker_scales_to_many_tracks() -> void:
	var picker := TrackPicker.new()
	picker.custom_minimum_size = Vector2(420, 400)
	add_child_autofree(picker)
	picker.set_tracks(_many(40), "user:p07")
	await wait_physics_frames(2)
	assert_eq(picker.row_count(), 42)
	assert_true(picker.search.visible)
	assert_eq(picker.selected_id(), "user:p07")
	assert_true(picker.row_of("user:p07").button_pressed)
	assert_false(picker.row_of("limoilou").button_pressed)
	watch_signals(picker)
	picker.search.text = "piste 3"
	picker.search.text_changed.emit(picker.search.text)
	assert_eq(picker.row_count(), 10)
	assert_eq(picker.selected_id(), "user:p30")
	assert_signal_emitted_with_parameters(picker, "track_selected", ["user:p30"])
	picker.row_of("user:p35").pressed.emit()
	assert_eq(picker.selected_id(), "user:p35")
	assert_signal_emitted_with_parameters(picker, "track_selected", ["user:p35"])


func test_rows_show_kind_and_unplayable_badges() -> void:
	var picker := TrackPicker.new()
	add_child_autofree(picker)
	var infos := _many(1)
	infos.append(_info("user:draft", "Brouillon", false, false))
	picker.set_tracks(infos)
	var texts := _labels(picker.row_of("limoilou"))
	assert_has(texts, Txt.Tracks.BADGE_BUILTIN.to_upper())
	assert_has(_labels(picker.row_of("user:p00")), Txt.Tracks.BADGE_USER.to_upper())
	assert_has(_labels(picker.row_of("user:draft")), Txt.Tracks.UNPLAYABLE_BADGE.to_upper())
	var all := _labels(picker)
	assert_has(all, Txt.Tracks.group_header(true, 2).to_upper())
	assert_has(all, Txt.Tracks.group_header(false, 2).to_upper())


func test_empty_user_group_offers_creation() -> void:
	var picker := TrackPicker.new()
	add_child_autofree(picker)
	picker.set_tracks(_many(0))
	assert_has(_labels(picker), Txt.Tracks.NO_USER_TRACKS)
	var create := picker.find_child("CreateButton", true, false) as KitButton
	assert_not_null(create)
	watch_signals(picker)
	create.pressed.emit()
	assert_signal_emitted(picker, "create_requested")
	picker.show_create = false
	picker.set_tracks(_many(0))
	assert_null(picker.find_child("CreateButton", true, false))


func test_picker_reads_the_library_with_user_tracks() -> void:
	var copy := TrackLibrary.duplicate_track("limoilou", "Ma Limoilou")
	TrackLibrary.save_user(TrackDocument.create_default().to_dict(), "Brouillon")
	var picker := TrackPicker.new()
	add_child_autofree(picker)
	picker.reload()
	assert_eq(picker.row_count(), 3, "race pickers skip the unplayable draft")
	assert_not_null(picker.row_of(copy))
	picker.playable_only = false
	picker.reload(copy)
	assert_eq(picker.row_count(), 4)
	assert_eq(picker.selected_id(), copy)


func test_thumbnails_are_cached_per_track_version() -> void:
	TrackThumb.clear_cache()
	var a := TrackThumb.new()
	var b := TrackThumb.new()
	add_child_autofree(a)
	add_child_autofree(b)
	a.set_info(TrackLibrary.info("limoilou"))
	b.set_info(TrackLibrary.info("limoilou"))
	assert_true(a.has_shape())
	assert_eq(TrackThumb.cache_size(), 1)
	var shape := TrackThumb.shape_of(TrackLibrary.load("limoilou"))
	assert_lte((shape["road"] as PackedVector2Array).size(), TrackThumb.MAX_POINTS + 2)
	assert_eq((shape["corners"] as PackedVector2Array).size(), TrackLibrary.info("limoilou").corner_count)
	for p: Vector2 in shape["road"]:
		assert_between(p.x, 0.0, 1.0)
		assert_between(p.y, 0.0, 1.0)
	b.set_info(null)
	assert_false(b.has_shape())


func test_dialog_picks_and_cancels() -> void:
	TrackLibrary.duplicate_track("orsainville", "Ma piste")
	var dialog := TrackPickerDialog.open(self, "orsainville")
	await wait_physics_frames(2)
	assert_eq(dialog.picker.selected_id(), "orsainville")
	assert_eq(dialog.picker.row_count(), 3)
	watch_signals(dialog)
	dialog.picker.select("user:ma_piste", true)
	dialog.choose_button.pressed.emit()
	assert_signal_emitted_with_parameters(dialog, "decided", ["user:ma_piste"])
	var other := TrackPickerDialog.open(self, "limoilou")
	watch_signals(other)
	other.close()
	assert_signal_emitted_with_parameters(other, "decided", [""])
	await wait_seconds(0.3)


func test_dialog_create_request() -> void:
	var dialog := TrackPickerDialog.open(self, "limoilou")
	watch_signals(dialog)
	dialog.picker.create_requested.emit()
	assert_signal_emitted_with_parameters(dialog, "decided", [TrackPickerDialog.CREATE])
	await wait_seconds(0.3)


func _labels(root: Node) -> Array:
	var out: Array = []
	for n in root.find_children("*", "Label", true, false):
		out.append((n as Label).text)
	return out
