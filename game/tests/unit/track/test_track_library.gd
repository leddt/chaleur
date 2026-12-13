extends GutTest


func test_list_contains_shipped_tracks() -> void:
	var by_id: Dictionary = {}
	for info in TrackLibrary.list():
		by_id[info.id] = info
	assert_true(by_id.has("limoilou"))
	assert_true(by_id.has("orsainville"))
	var limoilou: TrackInfo = by_id["limoilou"]
	assert_eq(limoilou.name, "Limoilou")
	assert_eq(limoilou.default_laps, 2)
	assert_eq(limoilou.space_count, 69)
	assert_eq(limoilou.corner_count, 4)
	assert_eq((by_id["orsainville"] as TrackInfo).corner_count, 5)


func test_list_is_builtins_then_user_each_sorted_by_name() -> void:
	var all := TrackLibrary.list()
	var builtin := TrackLibrary.list_builtin()
	assert_eq(all.size(), builtin.size() + TrackLibrary.list_user().size())
	for i in all.size():
		assert_eq(all[i].is_builtin, i < builtin.size(), "built-ins come first")
	for group: Array[TrackInfo] in [builtin, TrackLibrary.list_user()]:
		for i in range(1, group.size()):
			assert_true(group[i - 1].name.naturalnocasecmp_to(group[i].name) <= 0)


func test_load_is_cached_and_unknown_is_null() -> void:
	assert_same(TrackLibrary.load("limoilou"), TrackLibrary.load("limoilou"))
	assert_null(TrackLibrary.load("does_not_exist"))


func test_paths_for_ids() -> void:
	assert_eq(TrackLibrary.path_for("limoilou"), "res://assets/tracks/limoilou.json")
	assert_eq(TrackLibrary.path_for("user:my_track"), "user://tracks/my_track.json")


func test_model_keeps_raw_document() -> void:
	var model := TrackLibrary.load("orsainville")
	assert_eq(int(model.document.get("start_space", -1)), 41)
	var copy := TrackLibrary.from_document(model.document, "copy")
	assert_eq(copy.space_count(), model.space_count())
