extends GutTest

const Fx := preload("res://tests/unit/track/track_fixtures.gd")

var _model: TrackModel


func before_each() -> void:
	_model = TrackLibrary.from_document(Fx.sample_document(), "bind_test")


func test_invalid_documents_are_rejected() -> void:
	assert_null(TrackLibrary.from_document({}, "x"))
	assert_null(TrackLibrary.from_document({"version": 1, "spline": {"points": []}}, "x"))
	var two_points := Fx.sample_document()
	two_points.spline.points.resize(2)
	assert_null(TrackLibrary.from_document(two_points, "x"))


func test_metadata_from_document() -> void:
	assert_eq(_model.id, "bind_test")
	assert_eq(_model.name, "Bind Test")
	assert_eq(_model.start_heat, 5)
	assert_eq(_model.start_stress, 1)
	assert_eq(_model.default_laps, TrackDocument.DEFAULT_LAPS)
	assert_eq(_model.start_geom, 3)


func test_corners_are_reindexed_from_start_line() -> void:
	var corners := _model.corners()
	assert_eq(corners.size(), 2)
	assert_eq(corners[0].id, _model.geom_to_play(5))
	assert_eq(corners[0].limit, 4)
	assert_eq(corners[0].number, 1)
	assert_eq(corners[1].id, _model.geom_to_play(10))
	assert_eq(corners[1].number, 2)
	assert_eq(_model.corner(corners[1].id), corners[1])
	assert_null(_model.corner(999))


func test_to_race_track() -> void:
	var rt := _model.to_race_track(3)
	assert_eq(rt.id, "bind_test")
	assert_eq(rt.name, "Bind Test")
	assert_eq(rt.laps, 3)
	assert_eq(rt.space_count, _model.space_count())
	assert_eq(rt.spots.size(), rt.space_count)
	assert_eq(rt.spot_count(0), 2)
	assert_eq(rt.start_heat, 5)
	assert_eq(rt.start_stress, 1)
	assert_eq(rt.grid_per_space, 2)
	assert_eq(rt.corners.size(), 2)
	assert_eq(rt.corners[0].id, _model.geom_to_play(5))
	assert_eq(rt.corners[0].number, 1)
	assert_eq(rt.corners[0].limit, 4)
	assert_eq(_model.to_race_track(0).laps, 1)


func test_golden_tracks_race_track_corner_numbers() -> void:
	var rt := TrackLibrary.load("orsainville").to_race_track(2)
	var numbered: Array = []
	for c in rt.corners:
		numbered.append([c.number, c.id, c.limit])
	assert_eq(numbered, [[1, 11, 5], [2, 19, 2], [3, 26, 4], [4, 38, 3], [5, 46, 4]])
	assert_eq(rt.finish_progress(), 120)


func test_play_geom_mapping_roundtrip() -> void:
	var n := _model.space_count()
	for play in n:
		assert_eq(_model.geom_to_play(_model.play_to_geom(play)), play)
	assert_eq(_model.play_to_geom(0), 3)
	assert_eq(_model.play_to_geom(-1), posmod(2, n))


func test_pose_is_continuous_and_heads_forward() -> void:
	var a := _model.pose(4.0, 0.0)
	var b := _model.pose(4.5, 0.0)
	var c := _model.pose(5.0, 0.0)
	assert_gt(a.x.length(), 0.9)
	assert_lt(a.origin.distance_to(b.origin), a.origin.distance_to(c.origin))
	assert_gt(a.x.dot(c.origin - a.origin), 0.0, "heading points to the next space")


func test_negative_progress_is_the_start_grid() -> void:
	var n := _model.space_count()
	assert_eq(_model.pose(-1.0, 1.0), _model.pose(float(n - 1), 1.0))
	assert_eq(_model.pose(-2.0, 0.0), _model.pose(float(n - 2), 0.0))


func test_fractional_spot_lerps_between_lanes() -> void:
	var p0 := _model.pose(6.0, 0.0).origin
	var p1 := _model.pose(6.0, 1.0).origin
	assert_almost_eq(_model.pose(6.0, 0.5).origin.distance_to(p0.lerp(p1, 0.5)), 0.0, 0.001)


func test_race_line_flip_swaps_spots_in_flipped_sector() -> void:
	# Sector after corner 5 spans geometric spaces 6..10 and is flipped.
	assert_true(_model.geom_race_line_flipped(7))
	assert_false(_model.geom_race_line_flipped(12))
	var center := Vector2(400, 300)
	var flipped := _model.geom_to_play(7)
	var plain := _model.geom_to_play(12)
	assert_gt(_model.pose(flipped, 0).origin.distance_to(center), _model.pose(flipped, 1).origin.distance_to(center))
	assert_lt(_model.pose(plain, 0).origin.distance_to(center), _model.pose(plain, 1).origin.distance_to(center))


func test_kerbs_are_indexed_by_geom_space() -> void:
	assert_true(_model.geom_kerb(5).inside)
	assert_true(_model.geom_kerb(5).outside)
	assert_false(_model.geom_kerb(8).inside)
	assert_true(_model.geom_kerb(8).outside)
	assert_null(_model.geom_kerb(9), "kerb without sides is dropped")


func test_lines_span_the_road() -> void:
	var start := _model.start_line()
	assert_almost_eq(start.a.distance_to(start.b), TrackGeometry.ROAD_HALF_WIDTH * 2.0, 0.01)
	assert_almost_eq(start.center().distance_to(_model.segmentation.frontiers[3].center), 0.0, 0.001)
	var corner := _model.corners()[0]
	var line := _model.corner_line(corner.id)
	assert_almost_eq(line.center().distance_to(_model.segmentation.frontiers[6].center), 0.0, 0.001)
	assert_true(_model.geom_frontier_is_corner_line(6))
	assert_false(_model.geom_frontier_is_corner_line(5))


func test_badge_position_sides_and_offset() -> void:
	var center := Vector2(400, 300)
	var outside := _model.corners()[0]
	var inside := _model.corners()[1]
	var fr_out := _model.segmentation.frontiers[6]
	var fr_in := _model.segmentation.frontiers[11]
	assert_gt(outside.badge_position.distance_to(center), fr_out.center.distance_to(center))
	assert_lt(inside.badge_position.distance_to(center), fr_in.center.distance_to(center))
	var natural := fr_in.center + fr_in.inside_normal * (TrackGeometry.ROAD_HALF_WIDTH + TrackGeometry.CORNER_BADGE_GAP)
	assert_almost_eq(inside.badge_position.distance_to(natural + Vector2(2, -1)), 0.0, 0.001)


func test_bounds_contain_every_space() -> void:
	var rect := _model.bounds()
	for play in _model.space_count():
		assert_true(rect.has_point(_model.space_center(play)))
