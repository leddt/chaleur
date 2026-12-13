extends GutTest

## Editing helpers (spline, spaces / corners / kerbs / sectors, décor) and
## the document they produce: TrackDocument round trip, v1 keys, playable model.

const SplineEdit := preload("res://ui/screens/track_editor/spline_edit.gd")
const SpaceEdit := preload("res://ui/screens/track_editor/space_edit.gd")
const DecorEdit := preload("res://ui/screens/track_editor/decor_edit.gd")


func _round_trip(doc: TrackDocument) -> void:
	var dict: Variant = JSON.parse_string(JSON.stringify(doc.to_dict()))
	var again := TrackDocument.parse(dict)
	assert_not_null(again, "edited document parses")
	assert_eq(JSON.parse_string(JSON.stringify(again.to_dict())), dict, "parse(to_dict()) is stable")
	for key in ["version", "name", "spline", "segmentation", "start_space", "corners", "kerbs",
			"sector_flip_race_line", "decorations", "colors", "ground_theme"]:
		assert_true((dict as Dictionary).has(key), "v1 key " + key)


func test_insert_and_remove_points() -> void:
	var doc := TrackDocument.create_default("x")
	var s := doc.spline
	var on_curve := s.to_curve2d().get_closest_point(Vector2(300, -250))
	var i := SplineEdit.insert_near(s, on_curve)
	assert_eq(s.point_count(), 5)
	assert_eq(i, 1, "inserted between the first two points")
	assert_almost_eq(s.get_point(i).position.distance_to(on_curve), 0.0, 1.0)
	assert_eq(SplineEdit.nearest_point(s, on_curve + Vector2(3, 3), 10.0), i)
	assert_true(SplineEdit.remove(s, i))
	assert_true(SplineEdit.remove(s, 0))
	assert_false(SplineEdit.remove(s, 0), "never below 3 points")
	assert_eq(s.point_count(), TrackSpline.MIN_POINTS)
	_round_trip(doc)


func test_point_types_keep_the_shape() -> void:
	var s := TrackDocument.create_default("x").spline
	var auto := SplineEdit.handles(s, 1)
	SplineEdit.set_type(s, 1, TrackSpline.PointType.FREE)
	assert_eq(SplineEdit.handles(s, 1), auto, "FREE bakes the automatic handles")
	SplineEdit.set_type(s, 1, TrackSpline.PointType.TENSION)
	assert_almost_eq(s.get_point(1).tension, 1.0, 0.001)
	SplineEdit.set_tension(s, 1, 9.0)
	assert_eq(s.get_point(1).tension, SplineEdit.MAX_TENSION)
	assert_eq(SplineEdit.next_type(TrackSpline.PointType.FREE), TrackSpline.PointType.AUTO_SMOOTH)


func test_free_handles_follow_the_mouse() -> void:
	var s := TrackDocument.create_default("x").spline
	SplineEdit.set_type(s, 0, TrackSpline.PointType.FREE)
	SplineEdit.set_out_handle_world(s, 0, Vector2(100, -300))
	assert_eq(SplineEdit.out_handle_world(s, 0), Vector2(100, -300))
	SplineEdit.set_in_handle_world(s, 0, Vector2(-50, -260))
	assert_eq(s.get_point(0).in_handle, Vector2(-50, 0))


func test_corners_kerbs_start_and_sectors() -> void:
	var doc := TrackDocument.create_default("Ovale")
	var model := TrackModel.from_document(doc, "t")
	var n := model.space_count()
	assert_true(n > 12)
	assert_eq(SpaceEdit.sectors(doc, n).size(), 1, "no corner: one sector, the whole lap")
	SpaceEdit.toggle_corner(doc, 5, 3)
	SpaceEdit.toggle_corner(doc, 20, 99)
	assert_eq(SpaceEdit.corner_at(doc, 20).limit, TrackValidator.MAX_CORNER_LIMIT, "limit clamped")
	var sectors := SpaceEdit.sectors(doc, n)
	assert_eq(sectors.size(), 2)
	assert_eq(sectors[0], {"from": 6, "to": 20, "key": 5})
	assert_eq(sectors[1]["from"], 21)
	assert_eq(sectors[1]["to"], 5, "the last sector wraps past the start")
	assert_eq(SpaceEdit.sector_index_at(doc, n, 2), 1)
	SpaceEdit.toggle_flip(doc, 20)
	assert_true(SpaceEdit.is_flipped(doc, 20))
	SpaceEdit.toggle_corner(doc, 20)
	assert_null(SpaceEdit.corner_at(doc, 20))
	assert_false(SpaceEdit.is_flipped(doc, 20), "removing a corner drops its sector flip")
	SpaceEdit.set_kerb(doc, 7, true, false)
	assert_true(SpaceEdit.kerb_at(doc, 7).inside)
	SpaceEdit.set_kerb(doc, 7, false, false)
	assert_null(SpaceEdit.kerb_at(doc, 7))
	SpaceEdit.set_start_after(doc, n, n - 1)
	assert_eq(doc.start_space, 0)
	SpaceEdit.set_start_after(doc, n, 3)
	assert_true(SpaceEdit.is_start_after(doc, n, 3))
	assert_eq(SpaceEdit.display_number(doc, n, 4), 1)
	_round_trip(doc)


func test_edited_corners_reach_the_race_track() -> void:
	var doc := TrackDocument.create_default("Ovale")
	var n := TrackModel.from_document(doc, "t").space_count()
	for s in [8, 22, 36]:
		SpaceEdit.toggle_corner(doc, s, 4)
	SpaceEdit.corner_at(doc, 22).limit = 2
	SpaceEdit.flip_corner_side(SpaceEdit.corner_at(doc, 22))
	var model := TrackModel.from_document(doc, "t")
	assert_eq(model.space_count(), n)
	var limits: Array = model.corners().map(func(c: TrackCorner) -> int: return c.limit)
	assert_eq(limits, [4, 2, 4])
	assert_false(SpaceEdit.corner_at(doc, 22).outside)
	assert_false(TrackValidator.has_errors(TrackValidator.check(doc.to_dict())), "a playable oval")


func test_space_hit_test_and_quads() -> void:
	var doc := TrackDocument.create_default("x")
	var model := TrackModel.from_document(doc, "t")
	var seg := model.segmentation
	for g in [0, 7, model.space_count() - 1]:
		var center := model.space_center(model.geom_to_play(g))
		assert_eq(SpaceEdit.space_at(seg, center), g)
		assert_true(SpaceEdit.space_quads(seg, g).size() >= 1)
	assert_eq(SpaceEdit.space_at(seg, Vector2.ZERO), -1, "the infield is not a space")


func test_decor_place_hit_and_transforms() -> void:
	var doc := TrackDocument.create_default("x")
	var items := doc.decorations
	items.append(DecorEdit.make_item(TrackDecor.ROCK, Vector2(600, 0), 7))
	items.append(DecorEdit.make_item(TrackDecor.BLEACHERS, Vector2(700, 100), 9))
	assert_eq(DecorEdit.hit_index(items, Vector2(601, 1)), 0)
	assert_eq(DecorEdit.hit_index(items, Vector2(700, 100)), 1)
	assert_eq(DecorEdit.hit_index(items, Vector2(0, 0)), -1)
	var snaps: Array[Dictionary] = [{"index": 0, "item": DecorEdit.copy(items[0])}, {"index": 1, "item": DecorEdit.copy(items[1])}]
	DecorEdit.apply_move(items, snaps, Vector2(10, -5))
	assert_eq(items[0].position, Vector2(610, -5))
	DecorEdit.apply_scale(items, snaps, Vector2(650, 50), 2.0)
	assert_eq(items[0].scale, 2.0)
	assert_eq(items[1].scale, 1.0, "bleachers grow in size, not scale")
	assert_eq(items[1].size.x, TrackDecor.BLEACHER_DEFAULT_SIZE.x * 2.0)
	DecorEdit.apply_rotate(items, snaps, Vector2(650, 50), PI * 0.5)
	assert_almost_eq(items[0].rotation, PI * 0.5, 0.0001)
	var start := DecorEdit.copy(items[1])
	start.rotation = 0.0
	DecorEdit.apply_resize(items[1], start, "e", start.position + Vector2(100, 0))
	assert_almost_eq(items[1].size.x, 100.0 + start.size.x * 0.5, 0.01, "east edge follows the mouse")
	assert_almost_eq(items[1].position.x - items[1].size.x * 0.5, start.position.x - start.size.x * 0.5, 0.01, "west edge stays")
	_round_trip(doc)
	var parsed := TrackDocument.parse(doc.to_dict())
	assert_eq(parsed.decorations.size(), 2)
	assert_eq(parsed.decorations[0].rng_seed, 7)
