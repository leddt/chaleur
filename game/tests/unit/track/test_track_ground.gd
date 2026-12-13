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
	assert_eq(TrackGround.preset("lava").base, TrackGround.preset(TrackGround.GRASS).base)
	var seen := {}
	for theme in TrackGround.THEMES:
		seen[TrackGround.preset(theme).base.to_html()] = true
	assert_eq(seen.size(), TrackGround.THEMES.size())


func test_params_in_range() -> void:
	for theme in TrackGround.THEMES:
		var p := TrackGround.preset(theme)
		assert_between(p.contrast, 0.0, 1.0, theme)
		assert_between(p.apron, 0.0, 1.0, theme)
		assert_between(p.shadow, 0.2, 0.7, theme)
		assert_between(p.tooth, 0.0, 0.03, theme + ": tooth stays a whisper")
		assert_lt(p.vein.get_luminance(), p.base.get_luminance(), theme + ": vein darker")
		assert_gt(p.accent.get_luminance(), p.base.get_luminance(), theme + ": accent lighter")


func test_light_grounds_stay_below_the_cream_cards() -> void:
	var card := Look.CARDBOARD.get_luminance()
	for theme in TrackGround.THEMES:
		var p := TrackGround.preset(theme)
		assert_lt(p.accent.get_luminance(), card - 0.08, theme + ": no glare next to the cards")


func test_grounds_separate_from_default_asphalt() -> void:
	var asphalt := TrackStyle.DEFAULT_ASPHALT
	for theme in TrackGround.THEMES:
		var b := TrackGround.preset(theme).base
		var d := Vector3(b.r - asphalt.r, b.g - asphalt.g, b.b - asphalt.b).length()
		assert_gt(d, 0.15, theme)
	var rock := TrackGround.preset(TrackGround.ROCK).base
	assert_gt(rock.get_luminance() - asphalt.get_luminance(), 0.15, "rock reads lighter than the road")
