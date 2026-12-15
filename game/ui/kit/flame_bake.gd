extends RefCounted
## CPU side of the burning-text effect (KitFlameText): the flame palette, the
## shared noise texture, the one-time glyph raster and "plume" bake.
##
## The plume is what makes the shader cheap: instead of ray-marching up to the
## glyph for every pixel (v1: 64 steps), each row is derived once from the row
## below it, so flames come out of every glyph pixel, lean and widen as they rise.

## Plume texture resolution divisor (the plume is soft: half resolution is plenty).
const PLUME_DIV := 2.0
const NOISE_SIZE := 256
## Share of the neighbours' plume that spreads sideways each row (< 0.5).
const SKIRT := 0.45

static var _noise: Texture2D


## Flame colours from the Palette, hottest first (core, mid, edge, tip) + the glyph rim.
static func colors() -> Dictionary[StringName, Color]:
	return {
		&"core": Look.MUSTARD.lerp(Look.KERB_WHITE, 0.55),
		&"mid": Look.MUSTARD,
		&"edge": Look.HEAT,
		&"tip": Look.RACE_RED,
		&"rim": Look.INK.lerp(Look.RACE_RED, 0.2),
	}


## Seamless FBM noise shared by every burning label (generated once, synchronously).
static func noise_texture() -> Texture2D:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.seed = 7
		n.frequency = 2.0 / float(NOISE_SIZE)
		n.fractal_type = FastNoiseLite.FRACTAL_FBM
		n.fractal_octaves = 3
		var img := n.get_seamless_image(NOISE_SIZE, NOISE_SIZE, false, false, 0.1, true)
		img.convert(Image.FORMAT_L8)
		_noise = ImageTexture.create_from_image(img)
	return _noise


## Overdraw around the text box needed by flames of [param height] px leaning by
## [param lean] (px sideways per px up): Vector4(left, top, right, bottom).
static func margins(height: float, lean: float) -> Vector4:
	var spread := 0.35 * height + 6.0  # warp + widening of the plume
	return Vector4(ceilf(lean * height + spread), ceilf(height * 1.1 + 6.0),
		ceilf(spread * 0.5), ceilf(minf(spread * 0.5, 10.0)))


## Renders [param label]'s text in white with a black [param outline] (logical
## px) at [param origin] in a transparent [param size] box, [param os] texture
## pixels per logical pixel, through a one-shot SubViewport under [param host].
static func rasterize(host: Node, label: Label, origin: Vector2, size: Vector2, outline: int, os: float) -> Image:
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.size = Vector2i(ceili(size.x * os), ceili(size.y * os))
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var l := Label.new()
	l.text = label.text
	l.add_theme_font_override(&"font", label.get_theme_font(&"font"))
	l.add_theme_font_size_override(&"font_size", roundi(label.get_theme_font_size(&"font_size") * os))
	l.add_theme_color_override(&"font_color", Color.WHITE)
	l.add_theme_color_override(&"font_outline_color", Color.BLACK)
	l.add_theme_constant_override(&"outline_size", roundi(outline * 2 * os))
	l.position = origin * os
	vp.add_child(l)
	host.add_child(vp)
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img


## Plume texture for a glyph image rendered at [param os] (see [method plume]).
static func plume_texture(glyph: Image, os: float, height: float, lean: float) -> ImageTexture:
	var small := glyph.duplicate() as Image
	var div := PLUME_DIV * os
	small.resize(maxi(1, roundi(glyph.get_width() / div)), maxi(1, roundi(glyph.get_height() / div)),
		Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(plume(small, height / PLUME_DIV, lean))


## Bakes the plume from a coverage [param mask] (alpha channel). [param height]
## is the flame height in mask pixels, [param lean] the leftward drift per pixel
## of height. Returns an L8 image of the same size: 1 on the glyph, falling
## linearly to 0 at [param height] above it, with a soft skirt that widens a
## little per row (peaks keep their value, so thin strokes still get flames).
static func plume(mask: Image, height: float, lean: float) -> Image:
	var src := mask.duplicate() as Image
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	var w := src.get_width()
	var h := src.get_height()
	var data := src.get_data()
	var out := PackedByteArray()
	out.resize(w * h)
	var decay := 1.0 / maxf(height, 1.0)
	# Row y reads row y + 1 at x + lean (linear interpolation between columns
	# i and i + 1, i = x + shift): centre, and its left / right neighbours.
	var shift := int(floor(lean))
	var f := lean - float(shift)
	var below := PackedFloat32Array()
	below.resize(w + 4)  # padded: index x + 1 holds column x, borders stay 0
	var row := PackedFloat32Array()
	row.resize(w + 4)
	for y in range(h - 1, -1, -1):
		var base := y * w
		for x in w:
			var j := x + shift + 1  # padded index of column x + shift
			var carried := 0.0
			if j >= 1 and j + 2 < w + 4:
				var c := lerpf(below[j], below[j + 1], f)
				var side := lerpf(below[j - 1], below[j], f) + lerpf(below[j + 1], below[j + 2], f)
				carried = maxf(c, SKIRT * side)
			var v := maxf(float(data[(base + x) * 4 + 3]) / 255.0, carried - decay)
			row[x + 1] = v
			out[base + x] = int(v * 255.0 + 0.5)
		var tmp := below
		below = row
		row = tmp
	return Image.create_from_data(w, h, false, Image.FORMAT_L8, out)
