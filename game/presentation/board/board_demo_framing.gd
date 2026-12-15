extends RefCounted

## Framings and the theme contact sheet of board_demo_look.gd (debug tool).


## Framing 3: the six grid cars plus the nearest corner sign, grown 70.
static func grid_rect(board: BoardView, model: TrackModel) -> Rect2:
	var r := Rect2(board.car_position(0), Vector2.ZERO)
	var c := Vector2.ZERO
	for i in 6:
		r = r.expand(board.car_position(i))
		c += board.car_position(i) / 6.0
	var best := Vector2.ZERO
	var best_d := INF
	for corner in model.corners():
		var d := corner.badge_position.distance_to(c)
		if d < best_d:
			best_d = d
			best = corner.badge_position
	r = r.expand(best).grow(70.0)
	print("Framing 3: centre %s zoom %.3f" % [r.get_center(), minf(minf(1280.0 / r.size.x, 720.0 / r.size.y), 3.0)])
	return r


## Framing 4: the decoration whose [param window] holds the most kinds / items.
static func decor_centre(model: TrackModel, window: Vector2) -> Vector2:
	var best := Vector2.ZERO
	var best_score := -1.0
	for cand in model.decorations:
		var rect := Rect2(cand.position - window * 0.5, window)
		var kinds := {}
		var count := 0
		for item in model.decorations:
			if rect.has_point(item.position):
				kinds[item.type] = true
				count += 1
		var score := kinds.size() * 1000.0 + count
		if score > best_score:
			best_score = score
			best = cand.position
	print("Framing 4: centre %s zoom 2.0 (score %d)" % [best, best_score])
	return best


## Framing 5: the road point nearest to [param p].
static func nearest_road_point(model: TrackModel, p: Vector2) -> Vector2:
	var best := p
	var best_d := INF
	for q in model.baked_points():
		if q.distance_to(p) < best_d:
			best_d = q.distance_to(p)
			best = q
	print("Framing 5: centre %s zoom 1.5" % best)
	return best


## The five ground-theme crops on one 1280x720 sheet (shot 5).
static func theme_sheet(images: Array[Image], stage: Vector2i, cell: Vector2i) -> Control:
	var sheet := ColorRect.new()
	sheet.color = Palette.BG
	sheet.size = Vector2(stage)
	var gap := Vector2((1280.0 - 3.0 * cell.x) / 4.0, (720.0 - 2.0 * cell.y) / 3.0)
	for i in 6:
		var pos := Vector2(gap.x + (i % 3) * (cell.x + gap.x), gap.y + floori(i / 3.0) * (cell.y + gap.y))
		if i < images.size():
			var tr := TextureRect.new()
			tr.texture = ImageTexture.create_from_image(images[i])
			tr.position = pos
			sheet.add_child(tr)
		var label := Label.new()
		label.text = TrackGround.THEMES[i] if i < images.size() else "look: final"
		label.position = pos + Vector2(8, 4)
		label.add_theme_color_override(&"font_color", Palette.TEXT)
		label.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.8))
		label.add_theme_constant_override(&"shadow_offset_x", 1)
		label.add_theme_constant_override(&"shadow_offset_y", 1)
		sheet.add_child(label)
	return sheet
