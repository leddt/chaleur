extends GutTest


func test_normalize_known_and_fallback() -> void:
	assert_eq(TrackGround.normalize("grass"), TrackGround.GRASS)
	assert_eq(TrackGround.normalize("DIRT"), TrackGround.DIRT)
	assert_eq(TrackGround.normalize(" sand "), TrackGround.SAND)
	assert_eq(TrackGround.normalize("snow"), TrackGround.SNOW)
	assert_eq(TrackGround.normalize("ROCK"), TrackGround.ROCK)
	assert_eq(TrackGround.normalize(""), TrackGround.DEFAULT_THEME)
	assert_eq(TrackGround.normalize("lava"), TrackGround.DEFAULT_THEME)


func test_from_document_reads_ground_theme() -> void:
	assert_eq(TrackGround.from_document({}), TrackGround.DEFAULT_THEME)
	assert_eq(TrackGround.from_document({"ground_theme": "snow"}), TrackGround.SNOW)
	assert_eq(TrackLibrary.load("limoilou").ground_theme, TrackGround.DIRT)
	assert_eq(TrackLibrary.load("orsainville").ground_theme, TrackGround.GRASS)


func test_presets_differ_per_theme() -> void:
	assert_gt(TrackGround.preset(TrackGround.SAND).base.r, 0.5)
	assert_lt(TrackGround.preset(TrackGround.ROCK).base.r, 0.6)
	for theme in TrackGround.THEMES:
		var p := TrackGround.preset(theme)
		assert_gt(p.pattern_scale, 0.0, theme)
	assert_eq(TrackGround.preset("lava").base, TrackGround.preset(TrackGround.GRASS).base)
