extends GutTest
## Icon set renders crisp, coloured, cached textures.

const REQUIRED := [
	"heat", "cooldown", "stress", "boost", "adrenaline", "slipstream", "corner", "discard", "deck",
	"hand", "gear", "plus", "scrap", "adjust_limit", "salvage", "refresh", "direct_play", "accelerate",
	"flag", "trophy", "check", "cross", "lock", "eye", "eye_off", "help", "menu", "journal", "play",
	"pause", "fast_forward", "settings", "volume", "bot", "human", "network", "arrow_up", "arrow_down",
	"arrow_left", "arrow_right", "warning", "info", "car", "reduce_stress",
]


func test_required_icons_exist() -> void:
	for icon_name: String in REQUIRED:
		assert_true(Icons.has(StringName(icon_name)), icon_name)


func test_every_symbol_kind_has_an_icon() -> void:
	for kind: String in SymbolKind.ALL:
		assert_true(Icons.has(Icons.for_symbol(kind)), kind)
		assert_eq(Icons.for_symbol(kind), StringName(kind))


func test_icons_render_at_requested_size_with_ink() -> void:
	for icon_name: StringName in Icons.names():
		var image := Icons.render(icon_name, 32, Color.WHITE)
		assert_eq(image.get_size(), Vector2i(32, 32), String(icon_name))
		assert_gt(_opaque_pixels(image), 20, "%s draws something" % icon_name)


func test_icon_colour_is_applied() -> void:
	var image := Icons.render(&"check", 24, Color(1, 0, 0))
	var found := false
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a > 0.95:
				found = true
				assert_almost_eq(c.r, 1.0, 0.02)
				assert_almost_eq(c.g, 0.0, 0.02)
	assert_true(found, "fully opaque stroke pixels exist")


func test_textures_are_cached() -> void:
	var a := Icons.tex(&"heat", 20, Look.HEAT)
	var b := Icons.tex(&"heat", 20, Look.HEAT)
	assert_same(a, b)
	assert_ne(Icons.tex(&"heat", 24, Look.HEAT), a)
	assert_eq(a.get_size(), Vector2(20, 20))


func _opaque_pixels(image: Image) -> int:
	var n := 0
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.5:
				n += 1
	return n
