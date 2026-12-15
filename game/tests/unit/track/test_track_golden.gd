extends GutTest

## Pins the geometry of the shipped tracks to v1 (DESIGN §4). The JSON files in
## golden/ were produced by the v1 code (SplineTrackBind) and must match exactly.

const EPS := 0.0005


func _golden(track_id: String) -> Dictionary:
	return TrackLibrary.read_json("res://tests/unit/track/golden/%s_golden.json" % track_id)


func _play_corners(model: TrackModel) -> Array:
	var out: Array = []
	for c in model.corners():
		out.append("%d:%d" % [c.id, c.limit])
	return out


func test_limoilou_headline_numbers() -> void:
	var model := TrackLibrary.load("limoilou")
	assert_eq(model.space_count(), 69)
	assert_almost_eq(model.segmentation.total_length, 2646.96, 0.01)
	var expected := [0.0, 37.97, 75.48, 112.96, 150.58]
	for i in expected.size():
		assert_almost_eq(model.segmentation.frontiers[i].offset, expected[i], 0.01)
	assert_eq(_play_corners(model), ["11:7", "32:3", "48:3", "56:2"])


func test_orsainville_headline_numbers() -> void:
	var model := TrackLibrary.load("orsainville")
	assert_eq(model.space_count(), 60)
	assert_almost_eq(model.segmentation.total_length, 2269.83, 0.01)
	var expected := [0.0, 40.29, 85.22, 124.73, 160.56]
	for i in expected.size():
		assert_almost_eq(model.segmentation.frontiers[i].offset, expected[i], 0.01)
	# Sorted by number (lap order); v1 listed them in geometric order [19, 26, 38, 46, 11].
	assert_eq(_play_corners(model), ["11:5", "19:2", "26:4", "38:3", "46:4"])


func test_frontiers_match_v1_exactly() -> void:
	for track_id in ["limoilou", "orsainville"]:
		var gold := _golden(track_id)
		var model := TrackLibrary.load(track_id)
		assert_almost_eq(model.segmentation.total_length, float(gold.total_length), 0.000001)
		assert_eq(model.start_geom, int(gold.start_space))
		var frontiers: Array = gold.frontiers
		assert_eq(model.space_count(), frontiers.size())
		var worst := 0.0
		for i in frontiers.size():
			var g: Array = frontiers[i]
			var f := model.segmentation.frontiers[i]
			worst = maxf(worst, absf(f.offset - float(g[0])))
			worst = maxf(worst, f.center.distance_to(Vector2(g[1], g[2])))
			worst = maxf(worst, f.inside_normal.distance_to(Vector2(g[3], g[4])))
		assert_lt(worst, EPS, "%s frontier drift %f" % [track_id, worst])


func test_car_poses_match_v1_exactly() -> void:
	for track_id in ["limoilou", "orsainville"]:
		var gold := _golden(track_id)
		var model := TrackLibrary.load(track_id)
		var poses: Array = gold.poses
		var half_poses: Array = gold.half_poses
		var worst := 0.0
		for play in model.space_count():
			for spot in 2:
				var k := play * 2 + spot
				worst = maxf(worst, _pose_error(model.pose(float(play), float(spot)), poses[k]))
				worst = maxf(worst, _pose_error(model.pose(float(play) + 0.5, float(spot) * 0.5), half_poses[k]))
		assert_lt(worst, EPS, "%s pose drift %f" % [track_id, worst])


func test_v1_corner_mapping_is_preserved() -> void:
	for track_id in ["limoilou", "orsainville"]:
		var expected: Array = []
		for pair: Array in _golden(track_id).corners:
			expected.append("%d:%d" % [int(pair[0]), int(pair[1])])
		expected.sort()
		var actual := _play_corners(TrackLibrary.load(track_id))
		actual.sort()
		assert_eq(actual, expected, track_id)


func _pose_error(xf: Transform2D, g: Array) -> float:
	var heading := Vector2(g[2], g[3]).normalized()
	return maxf(xf.origin.distance_to(Vector2(g[0], g[1])), xf.x.normalized().distance_to(heading))
