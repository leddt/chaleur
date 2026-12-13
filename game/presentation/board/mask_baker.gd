extends RefCounted

## Paints and blurs the soft masks of a track (used by board_masks.gd).
## One render (white-ish footprints on black, additive) holds three channels:
##   R = road drop shadow (offset down-right, grown),
##   G = road footprint (the lighter "apron" around the track, once blurred),
##   B = scenery drop shadows (trees, rocks, bleachers).
## The blur is a native box pyramid (shrink_x2) followed by a cubic upscale:
## cheap, smooth, no per-pixel GDScript, safe to run on a worker thread. Blur
## radii are in world units (levels follow the texel size), so shadows are as
## soft on a big track as on a small one.

const PaintCanvas := preload("res://presentation/board/paint_canvas.gd")
const Bleachers := preload("res://presentation/board/decor_bleachers.gd")

## World units per texel of the render (before blurring), capped by MAX_SIDE.
## Coarse on purpose: everything is blurred, and the main-thread readback
## stays small.
const TEXEL := 2.5
const MAX_SIDE := 1024
const MIN_SIDE := 8
## World margin around the track and scenery (room for the wide halo).
const MARGIN := 260.0
## Light comes from the top-left: shadows fall down-right.
const LIGHT_OFFSET := Vector2(0.55, 0.85)
const ROAD_SHADOW_OFFSET := 6.0
const ROAD_SHADOW_GROW := 4.0
const HALO_GROW := 14.0
## Blur sizes (world units): tight shadow, wide shadow skirt, apron halo.
const TIGHT_BLUR := 5.0
const WIDE_BLUR := 20.0
const HALO_BLUR := 80.0
const ROOF_SHADOW_OFFSET := 11.0

const ROAD_SHADOW := Color(1, 0, 0)
const ROAD_HALO := Color(0, 1, 0)
const SCENERY_SHADOW := Color(0, 0, 1)


## World rect covered by the masks: track, every scenery footprint, plus MARGIN.
static func world_rect(model: TrackModel) -> Rect2:
	var r := model.bounds()
	for item in model.decorations:
		r = r.merge(item_bounds(item))
	return r.grow(MARGIN)


## World bounds of an item's footprint (conservative).
static func item_bounds(item: TrackDecor.Item) -> Rect2:
	var xf := item.xform()
	match item.type:
		TrackDecor.BLEACHERS:
			var h := Vector2(item.size.x * 0.5 + 2.0, item.size.y * 0.5 + 2.0)
			var box := Rect2(xf * -h, Vector2.ZERO)
			for c: Vector2 in [Vector2(h.x, -h.y), h, Vector2(-h.x, h.y)]:
				box = box.expand(xf * c)
			return box
		TrackDecor.ROCK:
			var r := TrackDecor.rock_shape(item).radius * 1.1 * item.scale
			return Rect2(item.position - Vector2(r, r), Vector2(r, r) * 2.0)
		_:
			var r := TrackDecor.tree_shape(item).canopy_radius * 1.2 * item.scale
			return Rect2(item.position - Vector2(r, r), Vector2(r, r) * 2.0)


## Render scale (texels per world unit): 1 / TEXEL, lowered so the longest
## side fits MAX_SIDE.
static func texel_scale(rect: Rect2) -> float:
	return minf(1.0 / TEXEL, float(MAX_SIDE) / maxf(maxf(rect.size.x, rect.size.y), 1.0))


## Render size in texels for a world rect (each side in [MIN_SIDE, MAX_SIDE]).
static func render_size(rect: Rect2) -> Vector2i:
	var k := texel_scale(rect)
	return Vector2i(
		clampi(ceili(rect.size.x * k), MIN_SIDE, MAX_SIDE),
		clampi(ceili(rect.size.y * k), MIN_SIDE, MAX_SIDE))


## Sizes of the three blurred textures: {tight, wide, halo}.
static func output_sizes(px: Vector2i) -> Dictionary:
	return {
		"tight": px,
		"wide": px,
		"halo": Vector2i(maxi(px.x >> 1, 1), maxi(px.y >> 1, 1)),
	}


## Pyramid levels giving a blur of [param world_blur] units at render scale
## [param k] (texels per world unit).
static func levels(world_blur: float, k: float) -> int:
	return clampi(roundi(log(maxf(world_blur * k, 1.0)) / log(2.0)), 1, 6)


## Throw-away SubViewport that renders the footprints once (add it to the
## tree, set its canvas_transform to [method canvas_transform], wait two
## frame_post_draw, read its texture, free it).
static func make_viewport(model: TrackModel, rect: Rect2) -> SubViewport:
	var vp := SubViewport.new()
	vp.name = "MaskBake"
	vp.size = render_size(rect)
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.position = rect.position
	bg.size = rect.size
	vp.add_child(bg)
	var canvas := PaintCanvas.new(func(c: CanvasItem) -> void: paint(c, model), "Paint")
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	canvas.material = add
	vp.add_child(canvas)
	return vp


## World rect -> render texels (only valid once the viewport is in the tree).
static func canvas_transform(rect: Rect2) -> Transform2D:
	var k := texel_scale(rect)
	return Transform2D(0.0, Vector2(k, k), 0.0, -rect.position * k)


## Blurs the raw render (scale [param k] texels per world unit) into
## {tight, wide, halo} Images (RGB8). Pure Image work: callable from a worker
## thread.
static func blur_all(raw: Image, k: float) -> Dictionary:
	var src := raw.duplicate() as Image
	src.convert(Image.FORMAT_RGB8)
	var sizes := output_sizes(src.get_size())
	return {
		"tight": blur(src, levels(TIGHT_BLUR, k), sizes["tight"]),
		"wide": blur(src, levels(WIDE_BLUR, k), sizes["wide"]),
		"halo": blur(src, levels(HALO_BLUR, k), sizes["halo"]),
	}


## Box pyramid + cubic upscale. The outer texel ring is cleared: the shaders
## sample with clamp-to-edge, so a lit edge texel would smear across the board.
static func blur(src: Image, level_count: int, out_size: Vector2i) -> Image:
	var img := src.duplicate() as Image
	for _i in level_count:
		if img.get_width() < 2 or img.get_height() < 2:
			break
		img.shrink_x2()
	var w := maxi(out_size.x, 1)
	var h := maxi(out_size.y, 1)
	img.resize(w, h, Image.INTERPOLATE_CUBIC)
	img.fill_rect(Rect2i(0, 0, w, 1), Color.BLACK)
	img.fill_rect(Rect2i(0, h - 1, w, 1), Color.BLACK)
	img.fill_rect(Rect2i(0, 0, 1, h), Color.BLACK)
	img.fill_rect(Rect2i(w - 1, 0, 1, h), Color.BLACK)
	return img


## Every footprint, in its channel (additive blending keeps channels apart).
static func paint(canvas: CanvasItem, model: TrackModel) -> void:
	var loop := TrackSegmenter.unique_loop(model.baked_points())
	_band(canvas, loop, TrackGeometry.ROAD_HALF_WIDTH + HALO_GROW, Vector2.ZERO, ROAD_HALO)
	_band(canvas, loop, TrackGeometry.ROAD_HALF_WIDTH + ROAD_SHADOW_GROW, LIGHT_OFFSET * ROAD_SHADOW_OFFSET, ROAD_SHADOW)
	for item in model.decorations:
		var xf := item.xform()
		var s := xf.get_scale().x
		match item.type:
			TrackDecor.TREE:
				var shape := TrackDecor.tree_shape(item)
				canvas.draw_circle(item.position + LIGHT_OFFSET * 7.0 * s, shape.canopy_radius * 0.95 * s,
					SCENERY_SHADOW, true, -1.0, true)
			TrackDecor.ROCK:
				var rs := TrackDecor.rock_shape(item)
				var poly := PackedVector2Array()
				for i in rs.radii.size():
					var ang := rs.rotation + TAU * float(i) / float(rs.radii.size())
					poly.append(xf * (Vector2(cos(ang), sin(ang)) * rs.radii[i]) + LIGHT_OFFSET * 4.0 * s)
				canvas.draw_colored_polygon(poly, SCENERY_SHADOW)
			TrackDecor.BLEACHERS:
				# The stand, and its raised roof casting a longer shadow.
				var l := Bleachers.layout(item, model)
				var stand := Rect2(-l.hx, -l.hy, l.hx * 2.0, l.hy * 2.0)
				canvas.draw_colored_polygon(_moved(_corners(xf, stand), LIGHT_OFFSET * 7.0), SCENERY_SHADOW)
				if l.roof_tiers > 0:
					var half := l.roof_half()
					var roof := Rect2(-half.x, l.roof_center_y() - half.y, half.x * 2.0, half.y * 2.0)
					canvas.draw_colored_polygon(_moved(_corners(xf, roof), LIGHT_OFFSET * ROOF_SHADOW_OFFSET), SCENERY_SHADOW)


## Closed band: one thick polyline plus joint discs (overlaps add up, the
## 8-bit target clamps them back to 1).
static func _band(canvas: CanvasItem, loop: PackedVector2Array, half_width: float, offset: Vector2, color: Color) -> void:
	if loop.size() < 3:
		return
	var pts := PackedVector2Array()
	for p in loop:
		pts.append(p + offset)
		canvas.draw_circle(p + offset, half_width, color, true, -1.0, true)
	pts.append(pts[0])
	canvas.draw_polyline(pts, color, half_width * 2.0, true)


static func _corners(xf: Transform2D, r: Rect2) -> PackedVector2Array:
	return xf * PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


static func _moved(pts: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	return Transform2D(0.0, by) * pts
