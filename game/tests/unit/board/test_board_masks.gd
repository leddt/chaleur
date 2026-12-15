extends GutTest

const Baker := preload("res://presentation/board/mask_baker.gd")
const BoardMasks := preload("res://presentation/board/board_masks.gd")
const EditorView := preload("res://ui/screens/track_editor/editor_view.gd")


## A private copy of a shipped track (never the shared library cache).
func _fresh(track_id: String) -> TrackModel:
	return TrackLibrary.from_document(TrackLibrary.read_document(track_id), track_id)


## Synthetic bake result (what the worker returns).
func _result() -> Dictionary:
	var out := {}
	for key: String in ["tight", "wide", "halo"]:
		var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
		img.fill(Color(0.5, 0.2, 0.7))
		out[key] = img
	return out


func _masks() -> BoardMasks:
	var masks: BoardMasks = BoardMasks.new()
	add_child_autofree(masks)
	return masks


func test_render_size_follows_texel_and_caps() -> void:
	var small := Rect2(-100, -50, 500, 250)
	assert_eq(Baker.render_size(small), Vector2i(200, 100), "1 texel per TEXEL world units")
	var huge := Rect2(0, 0, 8192, 2048)
	var px := Baker.render_size(huge)
	assert_eq(px.x, Baker.MAX_SIDE, "longest side capped")
	assert_eq(px.y, 256, "aspect kept under the cap")
	var tall := Rect2(0, 0, 1000, 9000)
	assert_eq(Baker.render_size(tall).y, Baker.MAX_SIDE)
	var tiny := Rect2(0, 0, 2, 2)
	assert_eq(Baker.render_size(tiny), Vector2i(Baker.MIN_SIDE, Baker.MIN_SIDE))


func test_blur_levels_follow_world_size() -> void:
	var k := 1.0 / Baker.TEXEL
	assert_eq(Baker.levels(Baker.TIGHT_BLUR, k), 1)
	assert_eq(Baker.levels(Baker.WIDE_BLUR, k), 3)
	assert_eq(Baker.levels(Baker.HALO_BLUR, k), 5)
	assert_eq(Baker.levels(Baker.HALO_BLUR, k * 0.5), 4, "coarser texels (capped render): fewer levels, same world blur")
	assert_eq(Baker.levels(0.1, k), 1, "at least one level")


func test_output_sizes_and_blur_keep_formats() -> void:
	var sizes := Baker.output_sizes(Vector2i(400, 200))
	assert_eq(sizes["tight"], Vector2i(400, 200))
	assert_eq(sizes["wide"], Vector2i(400, 200))
	assert_eq(sizes["halo"], Vector2i(200, 100))
	var raw := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	raw.fill_rect(Rect2i(16, 8, 32, 16), Color(1, 0, 1))
	raw.fill_rect(Rect2i(0, 0, 64, 2), Color(1, 1, 1))
	var out := Baker.blur_all(raw, 1.0 / Baker.TEXEL)
	assert_eq((out["tight"] as Image).get_size(), Vector2i(64, 32))
	assert_eq((out["halo"] as Image).get_size(), Vector2i(32, 16))
	assert_eq((out["wide"] as Image).get_format(), Image.FORMAT_RGB8)
	var centre := (out["tight"] as Image).get_pixel(32, 16)
	assert_gt(centre.r, 0.5, "footprint survives the blur")
	assert_lt(centre.g, 0.05, "channels stay apart")
	for key: String in out:
		var img: Image = out[key]
		@warning_ignore("integer_division")
		var mid := img.get_width() / 2
		assert_eq(img.get_pixel(mid, 0), Color.BLACK, "edge ring cleared (%s): no clamp smear" % key)


func test_world_rect_covers_track_and_scenery_footprints() -> void:
	var model := _fresh("orsainville")
	var rect := Baker.world_rect(model)
	assert_true(rect.encloses(model.bounds().grow(Baker.MARGIN - 1.0)))
	for item in model.decorations:
		assert_true(rect.encloses(Baker.item_bounds(item).grow(Baker.MARGIN - 1.0)))
	var px := Baker.render_size(rect)
	assert_lte(maxi(px.x, px.y), Baker.MAX_SIDE)


func test_wide_stand_at_the_edge_stays_inside_the_mask() -> void:
	var model := _fresh("limoilou")
	var far := model.bounds().end + Vector2(40, 40)
	var stand := TrackDecor.parse_item({"type": "bleachers", "position": [far.x, far.y], "seed": 3,
		"rotation": 0.6, "size": [TrackDecor.BLEACHER_MAX_WIDTH, 98]})
	model.decorations.append(stand)
	var rect := Baker.world_rect(model)
	var reach := Baker.item_bounds(stand).grow(Baker.ROOF_SHADOW_OFFSET + Baker.WIDE_BLUR * 2.0)
	assert_true(rect.encloses(reach), "shadow and blur of a 480-wide stand fit with margin")


func test_requests_are_debounced() -> void:
	var masks := _masks()
	masks.debounce = 0.3
	var model := _fresh("orsainville")
	for i in 4:
		masks.request(model, true)
		masks._process(0.1)
	assert_eq(masks.bakes_started, 0, "a burst of edits never bakes")
	assert_true(masks.is_baking(), "still pending")
	masks._process(0.31)
	assert_eq(masks.bakes_started, 1, "one bake once quiet")
	if masks.is_baking():
		await wait_for_signal(masks.baked, 5.0)
	assert_false(masks.is_baking())


func test_install_fades_in_then_settles() -> void:
	var masks := _masks()
	var model := _fresh("limoilou")
	masks._install(_result(), Rect2(0, 0, 100, 100), BoardMasks.signature(model))
	assert_true(masks.has_masks())
	assert_lt(masks.fade().x, 1.0, "fades in, no pop")
	assert_false(masks.is_settled())
	await wait_for_signal(masks.settled, 2.0)
	assert_eq(masks.fade(), Vector2.ONE)


func test_same_track_keeps_masks_new_track_hides_them() -> void:
	var masks := _masks()
	var model := _fresh("limoilou")
	masks._install(_result(), Rect2(0, 0, 100, 100), BoardMasks.signature(model))
	masks._fade_to(Vector2.ONE, 0.0)
	var edited := _fresh("limoilou")
	edited.decorations.pop_back()
	masks.request(edited, true)
	assert_true(masks.has_masks(), "same track edited: old masks shown until the swap")
	assert_eq(masks.fade(), Vector2.ONE)
	masks.request(_fresh("orsainville"), false)
	assert_false(masks.has_masks(), "another track: old masks hidden at once")
	assert_eq(masks.fade(), Vector2.ZERO)
	assert_true(masks.is_baking())
	masks.request(null, false)
	assert_false(masks.is_baking(), "no model, nothing to bake")


func test_stale_result_is_dropped() -> void:
	var masks := _masks()
	masks._stale = true
	masks._install(_result(), Rect2(0, 0, 100, 100), 1)
	assert_false(masks.has_masks(), "a newer request superseded this bake")
	assert_false(masks._stale)


func test_identical_request_bakes_nothing() -> void:
	var masks := _masks()
	var model := _fresh("orsainville")
	masks._install(_result(), Rect2(0, 0, 100, 100), BoardMasks.signature(model))
	masks.request(_fresh("orsainville"), false)
	assert_false(masks.is_baking(), "same geometry and scenery: nothing to bake")
	assert_true(masks.has_masks())
	model.decorations[0].position += Vector2(5, 0)
	masks.request(model, true)
	assert_true(masks.is_baking(), "scenery moved: re-bake")


func test_live_edit_dims_only_the_stale_group() -> void:
	var masks := _masks()
	var model := _fresh("orsainville")
	masks._install(_result(), Rect2(0, 0, 100, 100), BoardMasks.signature(model))
	masks._fade_to(Vector2.ONE, 0.0)
	model.decorations[0].position += Vector2(5, 0)
	masks.request(model, true, BoardMasks.DIM_SCENERY)
	await wait_seconds(BoardMasks.DIM_SECONDS + 0.1)
	assert_eq(masks.fade(), Vector2(1.0, 0.0), "scenery shadows dimmed, road kept")
	masks._pending = false
	masks._install(_result(), Rect2(0, 0, 100, 100), BoardMasks.signature(model))
	await wait_for_signal(masks.settled, 2.0)
	assert_eq(masks.fade(), Vector2.ONE, "re-baked: back in")


func test_detached_mid_blur_bakes_again_on_return() -> void:
	var holder := Node.new()
	add_child_autofree(holder)
	var masks: BoardMasks = BoardMasks.new()
	holder.add_child(masks)
	masks._model = _fresh("limoilou")
	masks._busy = true
	var raw := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var result := {}
	var blur := func() -> void:
		await masks._blur(raw, 1.0 / Baker.TEXEL, result)
		if not masks.is_inside_tree():
			masks._abandon()
	blur.call()
	holder.remove_child(masks)
	await wait_process_frames(30)
	assert_false(masks._busy, "not stuck busy")
	assert_eq(masks._task, -1, "worker joined")
	assert_false(result.is_empty(), "the blur finished without the tree")
	assert_true(masks.is_baking(), "bake pending for when it returns")
	holder.add_child(masks)
	assert_true(masks.is_processing(), "re-entering resumes the pending bake")
	await wait_process_frames(3)
	assert_eq(masks.bakes_started, 1)


func test_editor_debounce_outlasts_drag_rebuilds() -> void:
	assert_gt(EditorBoard.MASK_DEBOUNCE, EditorView.DRAG_REBUILD_S)


func test_editor_colour_edits_do_not_rebake() -> void:
	var board := EditorBoard.new()
	board.size = Vector2(640, 360)
	add_child_autofree(board)
	var model := _fresh("orsainville")
	board.show_track(model)
	assert_true(board.masks_pending())
	await wait_until(func() -> bool: return not board.masks_pending(), 5.0)
	model.ground_theme = TrackGround.SNOW
	model.style.vegetation_a = Color.RED
	board.refresh_layers(EditorBoard.STYLE)
	assert_false(board.masks_pending(), "colours are uniforms / redraws only")
	board.refresh_layers(EditorBoard.DECOR)
	assert_true(board.masks_pending(), "scenery moved: shadows re-bake")
