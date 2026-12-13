extends GutTest

## TrackDocument.to_dict: exact v1 round trip of the shipped files.

const Fixtures := preload("res://tests/unit/track/track_fixtures.gd")


func _file(track_id: String) -> Dictionary:
	return TrackLibrary.read_json("res://assets/tracks/%s.json" % track_id)


## What v1 would read back after writing (JSON.stringify then parse).
func _through_json(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d, "\t"))


func _assert_round_trip(track_id: String) -> void:
	var original := _file(track_id)
	var written := TrackDocument.parse(original).to_dict()
	var back := _through_json(written)
	assert_eq(back.keys().size(), original.keys().size(), "%s: same keys" % track_id)
	for key: String in original:
		assert_eq(back.get(key), original[key], "%s: field %s round-trips" % [track_id, key])
	assert_true(back == original, "%s: whole document identical" % track_id)


func test_limoilou_round_trips_exactly() -> void:
	_assert_round_trip("limoilou")


func test_orsainville_round_trips_exactly() -> void:
	_assert_round_trip("orsainville")


func test_written_document_builds_the_same_model() -> void:
	for track_id in ["limoilou", "orsainville"]:
		var original := TrackLibrary.from_document(_file(track_id), track_id)
		var again := TrackLibrary.from_document(_through_json(original.document), track_id)
		assert_eq(again.space_count(), original.space_count())
		assert_eq(again.start_geom, original.start_geom)
		for s in original.space_count():
			assert_almost_eq(again.space_center(s), original.space_center(s), Vector2(0.001, 0.001))
		assert_eq(again.corners().size(), original.corners().size())


func test_unknown_keys_survive_and_legacy_colors_are_replaced() -> void:
	var data := Fixtures.sample_document()
	data["author_note"] = "kept"
	data["asphalt_color"] = [0.5, 0.4, 0.3]
	var out := TrackDocument.parse(data).to_dict()
	assert_eq(out.get("author_note"), "kept")
	assert_false(out.has("asphalt_color"))
	assert_eq(out["colors"]["asphalt"]["base"], [0.5, 0.4, 0.3])


func test_written_fields_are_sorted_and_normalized() -> void:
	var data := Fixtures.sample_document()
	data["corners"] = [
		{"space": 10, "speed_limit": 3, "outside": false, "offset": [2.0, -1.0]},
		{"space": 5, "speed_limit": 4},
	]
	data["kerbs"] = [{"space": 4, "inside": false, "outside": false}, {"space": 2, "inside": true}]
	data["sector_flip_race_line"] = [7, {"key": 3}]
	var out := TrackDocument.parse(data).to_dict()
	assert_eq(out["corners"][0], {"space": 5, "speed_limit": 4, "outside": true, "offset": [0.0, 0.0]})
	assert_eq(out["kerbs"], [{"space": 2, "inside": true, "outside": false}])
	assert_eq(out["sector_flip_race_line"], [{"key": 3}, {"key": 7}])
	assert_eq(out["version"], TrackDocument.VERSION)


func test_default_document_is_a_valid_oval() -> void:
	var doc := TrackDocument.create_default("Neuve")
	var data := doc.to_dict()
	assert_true(TrackDocument.is_valid(data))
	assert_eq(data["name"], "Neuve")
	assert_eq((data["spline"]["points"] as Array).size(), 4)
	var model := TrackLibrary.from_document(data, "user:neuve")
	assert_not_null(model)
	assert_gt(model.space_count(), 30)
