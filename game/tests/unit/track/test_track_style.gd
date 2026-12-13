extends GutTest


func test_defaults_when_no_colors() -> void:
	var s := TrackStyle.from_document({})
	assert_eq(s.asphalt, TrackStyle.DEFAULT_ASPHALT)
	assert_true(s.grain_locked)
	assert_eq(s.grain_dark, TrackStyle.derive_dark(TrackStyle.DEFAULT_ASPHALT))
	assert_eq(s.grain_light, TrackStyle.derive_light(TrackStyle.DEFAULT_ASPHALT))
	assert_eq(s.race_line, TrackStyle.DEFAULT_RACE_LINE)
	assert_eq(s.kerb_a, TrackStyle.DEFAULT_KERB_A)
	assert_eq(s.space_edge, TrackStyle.DEFAULT_SPACE_EDGE)


func test_derived_grain_brackets_base() -> void:
	var base := TrackStyle.DEFAULT_ASPHALT
	assert_lt(TrackStyle.derive_dark(base).r, base.r)
	assert_gt(TrackStyle.derive_light(base).r, base.r)
	assert_eq(TrackStyle.derive_dark(base).a, 1.0)


func test_unlocked_grain_uses_stored_colors() -> void:
	var s := TrackStyle.from_document({"colors": {"asphalt": {
		"base": [0.5, 0.1, 0.1], "grain_dark": [0.1, 0.0, 0.0], "grain_light": [0.9, 0.4, 0.4], "grain_locked": false,
	}}})
	assert_false(s.grain_locked)
	assert_eq(s.asphalt, Color(0.5, 0.1, 0.1))
	assert_eq(s.grain_dark, Color(0.1, 0.0, 0.0))
	assert_eq(s.grain_light, Color(0.9, 0.4, 0.4))


func test_locked_grain_ignores_stored_colors() -> void:
	var s := TrackStyle.from_document({"colors": {"asphalt": {
		"base": [0.4, 0.4, 0.45], "grain_dark": [0, 0, 0], "grain_light": [1, 1, 1], "grain_locked": true,
	}}})
	assert_eq(s.grain_dark, TrackStyle.derive_dark(Color(0.4, 0.4, 0.45)))


func test_legacy_flat_asphalt_keys() -> void:
	var s := TrackStyle.from_document({"asphalt_color": [0.2, 0.3, 0.4], "asphalt_grain_locked": true})
	assert_eq(s.asphalt, Color(0.2, 0.3, 0.4))
	assert_eq(s.grain_dark, TrackStyle.derive_dark(s.asphalt))


func test_reads_every_color_field() -> void:
	var s := TrackStyle.from_document({"colors": {
		"race_line": [0.1, 0.2, 0.9],
		"centerline": [0.9, 0.9, 1.0],
		"start_line": [1.0, 0.2, 0.1],
		"corner_line": [0.1, 0.8, 0.2],
		"space_edge": [0.1, 0.1, 0.1, 0.5],
		"kerbs": {"a": [1.0, 0.0, 0.0], "b": [1.0, 1.0, 0.8]},
		"vegetation": {"a": [0.4, 0.6, 0.3], "b": [0.1, 0.3, 0.15]},
	}})
	assert_eq(s.race_line, Color(0.1, 0.2, 0.9))
	assert_eq(s.centerline, Color(0.9, 0.9, 1.0))
	assert_eq(s.start_line, Color(1.0, 0.2, 0.1))
	assert_eq(s.corner_line, Color(0.1, 0.8, 0.2))
	assert_eq(s.space_edge, Color(0.1, 0.1, 0.1, 0.5))
	assert_eq(s.kerb_a, Color(1.0, 0.0, 0.0))
	assert_eq(s.kerb_b, Color(1.0, 1.0, 0.8))
	assert_eq(s.vegetation_a, Color(0.4, 0.6, 0.3))
	assert_eq(s.vegetation_b, Color(0.1, 0.3, 0.15))


func test_shipped_track_style() -> void:
	var s := TrackLibrary.load("limoilou").style
	assert_almost_eq(s.asphalt.r, 0.32, 0.0001)
	assert_true(s.grain_locked)
