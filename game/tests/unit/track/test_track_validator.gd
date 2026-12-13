extends GutTest

## TrackValidator issues and TrackDocGuard (untrusted documents).

const Fixtures := preload("res://tests/unit/track/track_fixtures.gd")


func _keys(issues: Array[Dictionary]) -> Array:
	return issues.map(func(i: Dictionary) -> String: return str(i["key"]))


func _limoilou() -> Dictionary:
	return TrackLibrary.load("limoilou").document.duplicate(true)


func test_shipped_tracks_have_no_issue() -> void:
	for track_id in ["limoilou", "orsainville"]:
		var issues := TrackValidator.check(TrackLibrary.load(track_id).document)
		assert_eq(issues, [] as Array[Dictionary], track_id)
		assert_true(TrackLibrary.info(track_id).playable)


func test_new_oval_needs_a_name_and_a_corner() -> void:
	var issues := TrackValidator.check(TrackDocument.create_default().to_dict())
	assert_true(TrackValidator.has_errors(issues))
	assert_has(_keys(issues), "name_empty")
	assert_has(_keys(issues), "no_corner")


func test_corner_limits_and_placement() -> void:
	var data := _limoilou()
	data["corners"][0]["speed_limit"] = 9
	data["corners"].append({"space": 16, "speed_limit": 3})
	data["corners"].append({"space": 400, "speed_limit": 3})
	var issues := TrackValidator.check(data)
	var keys := _keys(issues)
	assert_has(keys, "corner_limit")
	assert_has(keys, "corners_adjacent")
	assert_has(keys, "corner_out_of_range")
	for i in issues:
		assert_true(i["severity"] in [TrackValidator.ERROR, TrackValidator.WARNING])
		assert_true(i["detail"] is Dictionary)


func test_corner_between_grid_rows_is_a_warning() -> void:
	var data := _limoilou()
	# start_space 4, 69 spaces: play id 67 = geometric 2 (between grid rows 1 and 2).
	data["corners"].append({"space": 2, "speed_limit": 5})
	var issues := TrackValidator.check(data)
	assert_has(_keys(issues), "corner_on_grid")
	assert_false(TrackValidator.has_errors(issues))


func test_start_cards_and_too_few_spaces() -> void:
	var data := _limoilou()
	data["start_heat"] = 13
	data["segmentation"]["forced_space_count"] = 10
	var keys := _keys(TrackValidator.check(data))
	assert_has(keys, "start_cards")
	assert_has(keys, "too_few_spaces")


func test_figure_eight_crosses_itself() -> void:
	var pts := []
	for i in 16:
		var t := TAU * float(i) / 16.0
		pts.append({"x": 600.0 * sin(t), "y": 300.0 * sin(t) * cos(t), "type": 0})
	var data := {"version": 1, "name": "Huit", "spline": {"points": pts},
			"corners": [{"space": 10, "speed_limit": 3}]}
	assert_has(_keys(TrackValidator.check(data)), "self_intersection")


func test_invalid_documents() -> void:
	assert_eq(_keys(TrackValidator.check({})), ["invalid_document"])
	var data := _limoilou()
	data["name"] = "x".repeat(TrackLibrary.MAX_NAME_LENGTH + 1)
	assert_has(_keys(TrackValidator.check(data)), "name_too_long")


# --- TrackDocGuard ------------------------------------------------------------------

func test_guard_accepts_shipped_and_sample_documents() -> void:
	assert_eq(TrackDocGuard.check(_limoilou()), "")
	assert_eq(TrackDocGuard.check(JSON.parse_string(JSON.stringify(_limoilou()))), "", "after JSON (floats)")
	assert_eq(TrackDocGuard.check(Fixtures.sample_document()), "")


func test_guard_refuses_bad_shapes() -> void:
	var bad: Array = []
	bad.append("not a dict")
	bad.append({"version": 1})
	var d := _limoilou()
	d["spline"]["points"][0]["x"] = "12"
	bad.append(d)
	d = _limoilou()
	d["spline"]["points"][0]["x"] = INF
	bad.append(d)
	d = _limoilou()
	d["corners"][0]["offset"] = Vector2(1, 2)
	bad.append(d)
	d = _limoilou()
	d["start_heat"] = 1000000
	bad.append(d)
	d = _limoilou()
	d["decorations"][0]["position"] = [1.0]
	bad.append(d)
	d = _limoilou()
	d["colors"]["race_line"] = "#ff0000"
	bad.append(d)
	d = _limoilou()
	d["segmentation"]["car_length"] = 0.5
	bad.append(d)
	d = _limoilou()
	d[7] = "int key"
	bad.append(d)
	d = _limoilou()
	d["spline"]["points"][1]["x"] = 19000.0
	d["spline"]["points"][1]["out"] = [19000.0, 19000.0]
	for i in 40:
		d["spline"]["points"].append({"x": -19000.0 if i % 2 else 19000.0, "y": float(i * 900 - 18000), "type": 0})
	bad.append(d)
	for i in bad.size():
		assert_eq(TrackDocGuard.check(bad[i]), "doc_invalid", "bad doc #%d" % i)
		assert_null(TrackLibrary.from_remote(bad[i], "user:x"), "bad doc #%d" % i)


func test_guard_caps_size() -> void:
	var d := _limoilou()
	d["filler"] = "x".repeat(TrackDocGuard.MAX_BYTES)
	assert_eq(TrackDocGuard.check(d), "doc_too_large")
	var many := _limoilou()
	for i in TrackDocGuard.MAX_DECORATIONS + 1:
		many["decorations"].append({"type": "tree", "position": [0.0, 0.0]})
	assert_ne(TrackDocGuard.check(many), "")


func test_from_remote_builds_the_model() -> void:
	var model := TrackLibrary.from_remote(_limoilou(), "user:copie")
	assert_not_null(model)
	assert_eq(model.space_count(), 69)
	assert_eq(model.id, "user:copie")
