extends RefCounted
## StyleBox and small texture factories shared by the theme builders and kit
## components. Everything is flat-drawn (no image assets) so it stays crisp at
## any window size.


## Rounded flat box. [param border] = 0 draws no border.
static func box(fill: Color, radius: int = Look.RADIUS_M, border: int = 0,
		border_color: Color = Color.TRANSPARENT, pad_h: float = 12.0, pad_v: float = 8.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(border)
	sb.border_color = border_color
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.anti_aliasing = true
	sb.corner_detail = 6
	return sb


## Box with a darker bottom lip: reads as a physical, pressable key.
static func key(fill: Color, lip: Color, radius: int = Look.RADIUS_M, pad_h: float = 18.0,
		pad_v: float = 9.0, lip_px: int = 3) -> StyleBoxFlat:
	var sb := box(fill, radius, 0, lip, pad_h, pad_v)
	sb.border_width_bottom = lip_px
	sb.content_margin_bottom = pad_v + 1.0
	return sb


## Pressed variant of [method key]: lip collapsed, content nudged down.
static func key_pressed(fill: Color, lip: Color, radius: int = Look.RADIUS_M, pad_h: float = 18.0,
		pad_v: float = 9.0) -> StyleBoxFlat:
	var sb := box(fill, radius, 0, lip, pad_h, pad_v)
	sb.border_width_top = 1
	sb.border_color = lip
	sb.content_margin_top = pad_v + 2.0
	return sb


## Adds a soft drop shadow to [param sb] and returns it.
static func with_shadow(sb: StyleBoxFlat, size: int = 10, alpha: float = 0.45,
		offset: Vector2 = Vector2(0, 4)) -> StyleBoxFlat:
	sb.shadow_color = Color(0, 0, 0, alpha)
	sb.shadow_size = size
	sb.shadow_offset = offset
	return sb


## Transparent box with a coloured ring drawn outside the control (focus ring).
static func focus_ring(color: Color = Look.TEXT, radius: int = Look.RADIUS_M + 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.set_border_width_all(2)
	sb.border_color = color
	sb.set_corner_radius_all(radius)
	sb.set_expand_margin_all(3)
	sb.anti_aliasing = true
	return sb


## Raised surface panel: subtle light top edge + shadow.
static func surface(fill: Color = Look.SURFACE, radius: int = Look.RADIUS_L, pad: float = 16.0) -> StyleBoxFlat:
	var sb := box(fill, radius, 1, Look.LINE_SOFT, pad, pad)
	sb.border_width_top = 2
	sb.border_color = fill.lightened(0.14)
	return with_shadow(sb, 14, 0.4, Vector2(0, 6))


## Recessed well (inputs, instrument insets).
static func inset(fill: Color = Look.SURFACE_LO, radius: int = Look.RADIUS_M, pad_h: float = 12.0,
		pad_v: float = 8.0) -> StyleBoxFlat:
	var sb := box(fill, radius, 1, Color(0, 0, 0, 0.5), pad_h, pad_v)
	sb.border_width_top = 2
	sb.border_color = Color(0, 0, 0, 0.55)
	return sb


## Builds a texture from an SVG document string, rendered at [param scale].
static func svg_texture(svg: String, scale: float = 1.0) -> ImageTexture:
	var image := Image.new()
	if image.load_svg_from_string(svg, scale) != OK:
		image = Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	return ImageTexture.create_from_image(image)


## Empty texture used to hide default theme icons.
static func blank(size: int = 1) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_empty(size, size, false, Image.FORMAT_RGBA8))


## "#rrggbb" for SVG fills.
static func svg_hex(color: Color) -> String:
	return "#" + color.to_html(false)
