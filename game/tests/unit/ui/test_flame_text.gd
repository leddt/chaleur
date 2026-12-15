extends GutTest
## KitFlameText (burning text): palette-driven shader params, still variant,
## overdraw margins, the plume bake, and the header wordmark switch.

const FlameBake := preload("res://ui/kit/flame_bake.gd")


func _param(f: KitFlameText, key: StringName) -> Variant:
	return f.material_flame.get_shader_parameter(key)


func test_shader_colours_come_from_the_palette() -> void:
	var f: KitFlameText = add_child_autofree(KitFlameText.make("CHALEUR", 76, KitFlameText.Style.TITLE))
	var c := FlameBake.colors()
	assert_eq(c[&"mid"], Look.MUSTARD)
	assert_eq(c[&"edge"], Look.HEAT)
	assert_eq(c[&"tip"], Look.RACE_RED)
	for key: StringName in [&"core", &"mid", &"edge", &"tip"]:
		assert_eq(_param(f, StringName("color_" + key)), c[key], str(key))
	assert_eq(_param(f, &"rim_color"), c[&"rim"])
	assert_eq(_param(f, &"burn_glyph"), 1.0, "title glyph burns")
	assert_eq(_param(f, &"flame_len"), f.flame_height)
	assert_not_null(_param(f, &"noise_tex"))


func test_winner_glyph_is_tinted() -> void:
	var f: KitFlameText = add_child_autofree(KitFlameText.make("Léa", Look.FS_XL, KitFlameText.Style.WINNER))
	assert_eq(_param(f, &"burn_glyph"), 0.0)
	assert_eq(_param(f, &"glyph_color"), Look.KERB_WHITE)
	assert_gt(f.flame_height, float(Look.FS_XL), "generous flames for the winner")


func test_still_variant_freezes_time() -> void:
	var f: KitFlameText = add_child_autofree(KitFlameText.make("CHALEUR", 40))
	assert_eq(f.still, KitFlameText.reduce_motion(), "follows the OS reduced-motion flag")
	f.still = false
	f.refresh()
	assert_eq(_param(f, &"motion"), 1.0)
	f.still = true
	f.still_phase = 0.8
	f.refresh()
	assert_eq(_param(f, &"motion"), 0.0)
	assert_eq(_param(f, &"phase"), 0.8)


func test_layout_size_is_the_text_and_flames_overdraw() -> void:
	var f: KitFlameText = add_child_autofree(KitFlameText.make("CHALEUR", 76, KitFlameText.Style.TITLE))
	await wait_physics_frames(1)
	var ts := f.text_size()
	assert_eq(f.get_combined_minimum_size(), ts, "flames do not push the layout")
	var m := f.overdraw()
	assert_gt(m.y, f.flame_height, "room above for the full flame height")
	assert_gt(m.x, f.lean * f.flame_height, "room on the left for the lean")
	assert_gt(m.z, 0.0)
	var r := f.flame_rect()
	assert_true(r.encloses(Rect2(Vector2.ZERO, f.size)))
	assert_eq(r.position, Vector2(-m.x, -m.y))


func test_headless_falls_back_to_a_label() -> void:
	var f: KitFlameText = add_child_autofree(KitFlameText.make("CHALEUR", 40))
	await wait_physics_frames(2)
	if DisplayServer.get_name() == "headless":
		assert_false(f.is_baked())
	var label := f.get_child(0) as Label
	assert_eq(label.text, "CHALEUR")


func test_amount_douse_and_ignite() -> void:
	var f: KitFlameText = add_child_autofree(KitFlameText.make("Max", Look.FS_XL, KitFlameText.Style.WINNER))
	f.set_amount(0.6)
	assert_eq(_param(f, &"amount"), 0.6)
	f.douse()
	assert_eq(_param(f, &"amount"), 0.0)
	f.ignite(0.0)
	assert_almost_eq(float(_param(f, &"amount")), 0.6, 0.001, "back to the resting amount")
	var subtle := KitFlameText.make("CHALEUR", Look.FS_M, KitFlameText.Style.SUBTLE)
	assert_lt(subtle.amount(), 1.0, "header prototype is low")
	assert_true(subtle.hover_boost)
	subtle.free()


func test_plume_rises_fades_and_leans_left() -> void:
	var mask := Image.create(40, 40, false, Image.FORMAT_RGBA8)
	mask.fill_rect(Rect2i(18, 30, 4, 10), Color.WHITE)  # a stroke at the bottom
	var p := FlameBake.plume(mask, 20.0, 0.5)
	assert_eq(p.get_format(), Image.FORMAT_L8)
	assert_almost_eq(p.get_pixel(19, 35).r, 1.0, 0.01, "full on the glyph")
	var mid := _row_peak(p, 20)
	assert_almost_eq(mid.y, 0.5, 0.08, "halfway up, half the plume")
	assert_lt(_row_peak(p, 12).y, 0.15, "nearly gone near the top")
	assert_eq(p.get_pixel(19, 5).r, 0.0, "nothing above the flame height")
	assert_lt(mid.x, 19.0, "leans left as it rises")


## (x of the brightest pixel, its value) on row [param y].
func _row_peak(img: Image, y: int) -> Vector2:
	var best := Vector2(-1, -1)
	for x in img.get_width():
		var v := img.get_pixel(x, y).r
		if v > best.y:
			best = Vector2(x, v)
	return best


func test_header_wordmark_is_off_by_default() -> void:
	assert_false(KitFlameText.HEADER_FLAMES, "lead decides (docs/shots/flames/optional_header_*)")
	var plain := KitFlameText.wordmark()
	assert_true(plain is Label)
	assert_eq((plain as Label).text, Txt.UI.APP_TITLE)
	plain.free()
	var lit := KitFlameText.wordmark(true)
	assert_true(lit is KitFlameText)
	lit.free()


func test_unknown_os_motion_answer_keeps_flames_animated() -> void:
	assert_false(KitFlameText.reduce_from_os(-1), "unknown (-1) must not freeze the flames")
	assert_false(KitFlameText.reduce_from_os(0))
	assert_true(KitFlameText.reduce_from_os(1))
