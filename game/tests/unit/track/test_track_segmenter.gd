extends GutTest

const Fx := preload("res://tests/unit/track/track_fixtures.gd")
const ALGOS: Array[TrackSegmenter.Algorithm] = [
	TrackSegmenter.Algorithm.CENTER_UNIFORM,
	TrackSegmenter.Algorithm.INNER_UNIFORM,
	TrackSegmenter.Algorithm.ADAPTIVE_INNER,
]


func test_all_algorithms_produce_closed_spaces() -> void:
	var spline := Fx.regular_spline(Vector2(400, 300), 160.0)
	for algo in ALGOS:
		var result := TrackSegmenter.segment(spline, Fx.segment_params(algo))
		assert_between(result.space_count(), 8, 180, "algo %s" % algo)
		assert_gt(result.total_length, 100.0)
		for i in result.space_count():
			var poses := result.space_slot_poses(i, 28.0, 0.45)
			assert_gt(poses[0].pos.distance_to(poses[1].pos), 20.0)


func test_shorter_car_length_yields_more_spaces() -> void:
	var spline := Fx.regular_spline(Vector2.ZERO, 200.0)
	var coarse := TrackSegmenter.segment(spline, Fx.segment_params(TrackSegmenter.Algorithm.INNER_UNIFORM, 60.0))
	var fine := TrackSegmenter.segment(spline, Fx.segment_params(TrackSegmenter.Algorithm.INNER_UNIFORM, 24.0))
	assert_gt(fine.space_count(), coarse.space_count())


func test_forced_space_count_is_respected() -> void:
	var spline := Fx.regular_spline(Vector2(400, 300), 160.0)
	for algo in ALGOS:
		var p := Fx.segment_params(algo, 40.0)
		p.forced_space_count = 20
		assert_eq(TrackSegmenter.segment(spline, p).space_count(), 20, "algo %s" % algo)


func test_inside_normal_points_toward_centroid() -> void:
	var result := TrackSegmenter.segment(
		Fx.regular_spline(Vector2(200, 200), 120.0),
		Fx.segment_params(TrackSegmenter.Algorithm.CENTER_UNIFORM, 40.0))
	var fr := result.frontiers[0]
	var inner := fr.center + fr.inside_normal * 12.6
	var outer := fr.center - fr.inside_normal * 12.6
	assert_lt(inner.distance_to(Vector2(200, 200)), outer.distance_to(Vector2(200, 200)))


func test_inside_normals_are_continuous_along_loop() -> void:
	var spline := TrackSpline.from_dict({"points": [
		{"x": 40, "y": 200}, {"x": 360, "y": 80}, {"x": 360, "y": 320},
	]})
	var result := TrackSegmenter.segment(spline, Fx.segment_params(TrackSegmenter.Algorithm.INNER_UNIFORM, 28.0))
	assert_gte(result.samples.size(), 4)
	for i in range(1, result.samples.size()):
		assert_gt(result.samples[i - 1].inside.dot(result.samples[i].inside), 0.0, "flip at %d" % i)


func test_empty_spline_returns_empty_result() -> void:
	var result := TrackSegmenter.segment(TrackSpline.new(), Fx.segment_params(TrackSegmenter.Algorithm.CENTER_UNIFORM))
	assert_eq(result.space_count(), 0)


func test_space_index_at_offset_wraps() -> void:
	var result := TrackSegmenter.segment(
		Fx.regular_spline(Vector2.ZERO, 150.0), Fx.segment_params(TrackSegmenter.Algorithm.INNER_UNIFORM))
	var n := result.space_count()
	assert_eq(result.space_index_at_offset(result.frontiers[3].offset + 0.5), 3)
	assert_eq(result.space_index_at_offset(result.total_length - 0.01), n - 1)
	assert_eq(result.space_index_at_offset(result.total_length + 0.5), 0)


func test_slot_poses_keep_outer_outside_in_tight_bend() -> void:
	var pts := Fx.regular_points(Vector2(200, 200), 120.0)
	pts[0] = {"x": 200, "y": 160}
	var result := TrackSegmenter.segment(
		TrackSpline.from_dict({"points": pts}), Fx.segment_params(TrackSegmenter.Algorithm.INNER_UNIFORM, 28.0))
	var best_i := 0
	var best_d := INF
	for i in result.space_count():
		var poses_i := result.space_slot_poses(i, 28.0, 0.45)
		var d := poses_i[0].pos.lerp(poses_i[1].pos, 0.5).distance_squared_to(Vector2(200, 160))
		if d < best_d:
			best_d = d
			best_i = i
	var poses := result.space_slot_poses(best_i, 28.0, 0.45)
	var centroid := Vector2(200, 200)
	assert_lt(poses[0].pos.distance_to(centroid), poses[1].pos.distance_to(centroid))
	assert_gt(poses[0].pos.distance_to(poses[1].pos), 20.0)
