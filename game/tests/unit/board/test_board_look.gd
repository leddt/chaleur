extends GutTest

const Ink := preload("res://presentation/board/ink.gd")
const Rocks := preload("res://presentation/board/decor_rocks.gd")
const Bleachers := preload("res://presentation/board/decor_bleachers.gd")
const Overlays := preload("res://presentation/board/board_overlays.gd")


func test_stroke_detail_follows_zoom_in_octaves() -> void:
	assert_eq(Ink.detail_for(1.0, 1.0), 1.0)
	assert_eq(Ink.detail_for(4.0, 1.0), 4.0, "max zoom: feather a quarter of a world unit")
	assert_eq(Ink.detail_for(0.5, 1.0), 0.5, "zoomed out: strokes still anti-aliased")
	assert_eq(Ink.detail_for(1.4, 1.0), 1.0, "within the band: no redraw")
	assert_eq(Ink.detail_for(1.6, 1.0), 2.0)
	assert_eq(Ink.detail_for(1.45, 2.0), 2.0, "hysteresis: no flapping at the band edge")
	assert_eq(Ink.detail_for(40.0, 1.0), Ink.MAX_DETAIL)


func test_detail_scales_coordinates_not_the_picture() -> void:
	var node := Node2D.new()
	autofree(node)
	assert_eq(Ink.k(node), 1.0)
	assert_true(Ink.set_detail(node, 4.0))
	assert_almost_eq(Ink.k(node), 4.0, 0.0001)
	assert_false(Ink.set_detail(node, 4.0), "same detail: no redraw")


func test_rocks_read_on_every_ground() -> void:
	for theme in TrackGround.THEMES:
		var rock := Rocks.base_color(theme)
		var ground := TrackGround.preset(theme).base
		assert_gt(absf(rock.get_luminance() - ground.get_luminance()), 0.1,
			"%s: rock separates from the ground" % theme)


func test_crowd_rows_face_the_road() -> void:
	var model := TrackLibrary.load("orsainville")
	var batch := Bleachers.DecorBatch.new()
	var stands := 0
	for item in model.decorations:
		if item.type == TrackDecor.BLEACHERS:
			Bleachers.add_crowd(batch, item, Bleachers.front_sign(item, model))
			stands += 1
	assert_gt(stands, 0)
	assert_gt(batch.size(), 0)
	for c: Color in batch._customs:
		assert_true(is_equal_approx(absf(c.b), 1.0), "road side passed to the crowd shader")


func test_shirts_stay_off_cream() -> void:
	for shirt in Bleachers.SHIRTS:
		var muted := shirt.lerp(Bleachers.CONCRETE, Bleachers.SHIRT_MUTE)
		assert_lt(muted.get_luminance(), 0.75, "no near-cream shirts (rows of eyes)")


func test_badges_shrink_on_small_previews() -> void:
	assert_eq(Overlays.badge_screen_scale(0.3, 720.0), 0.85, "full board: readable floor")
	assert_lt(Overlays.badge_screen_scale(0.3, 240.0), 0.6, "small preview: signs never smother the track")
	assert_eq(Overlays.badge_screen_scale(2.0, 240.0), 1.5)
