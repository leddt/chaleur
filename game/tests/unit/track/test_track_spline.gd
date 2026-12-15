extends GutTest

const Fx := preload("res://tests/unit/track/track_fixtures.gd")


func test_closed_curve2d_repeats_first_point() -> void:
	var curve := Fx.regular_spline(Vector2(640, 360), 180.0).to_curve2d()
	# 3 anchors + repeated first point to close (no Curve2D.closed in 4.7).
	assert_eq(curve.point_count, 4)
	assert_eq(curve.get_point_position(0), curve.get_point_position(3))


func test_baked_path_is_closed_loop() -> void:
	var baked := Fx.regular_spline(Vector2.ZERO, 100.0).baked_points(8.0)
	assert_gt(baked.size(), 6)
	var gap := baked[0].distance_to(baked[baked.size() - 1])
	assert_lt(gap, 4.0, "closed bake should nearly meet (gap=%s)" % gap)


func test_from_dict_reads_all_point_fields() -> void:
	var spline := TrackSpline.from_dict({"points": [
		{"x": 1.5, "y": 2.5, "type": 0},
		{"x": 10, "y": 0, "type": 1, "tension": 2.0},
		{"x": 5, "y": 8, "type": 2, "in": [0, -25], "out": [40, 0]},
		"garbage",
	]})
	assert_eq(spline.point_count(), 3)
	assert_eq(spline.get_point(0).position, Vector2(1.5, 2.5))
	assert_eq(spline.get_point(1).type, TrackSpline.PointType.TENSION)
	assert_eq(spline.get_point(1).tension, 2.0)
	assert_eq(spline.get_point(2).out_handle, Vector2(40, 0))
	assert_eq(spline.get_point(3).position, Vector2(1.5, 2.5), "index wraps")


func test_free_handles_reach_curve() -> void:
	var pts := Fx.regular_points(Vector2.ZERO, 100.0)
	pts[1]["type"] = TrackSpline.PointType.FREE
	pts[1]["in"] = [0.0, -25.0]
	pts[1]["out"] = [40.0, 0.0]
	var curve := TrackSpline.from_dict({"points": pts}).to_curve2d()
	assert_eq(curve.get_point_out(1), Vector2(40, 0))
	assert_eq(curve.get_point_in(1), Vector2(0, -25))


func test_higher_tension_lengthens_handles() -> void:
	var pts := Fx.regular_points(Vector2.ZERO, 100.0)
	pts[0]["type"] = TrackSpline.PointType.TENSION
	pts[0]["tension"] = 1.0
	var base := TrackSpline.from_dict({"points": pts}).to_curve2d().get_point_out(0).length()
	pts[0]["tension"] = 2.0
	var high := TrackSpline.from_dict({"points": pts}).to_curve2d().get_point_out(0).length()
	assert_almost_eq(high, base * 2.0, 0.001)


func test_auto_smooth_ignores_tension() -> void:
	var pts := Fx.regular_points(Vector2.ZERO, 100.0)
	var base := TrackSpline.from_dict({"points": pts}).to_curve2d().get_point_out(0)
	pts[0]["tension"] = 3.0
	assert_eq(TrackSpline.from_dict({"points": pts}).to_curve2d().get_point_out(0), base)
