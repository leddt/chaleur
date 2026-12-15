class_name Icons
extends RefCounted
## Crisp vector icons rendered from SVG at the exact pixel size requested.
##
## [codeblock]
## button.icon = Icons.tex(&"heat", 20)                 # white, tint via theme/modulate
## rect.texture = Icons.tex(&"cooldown", 32, Look.COOLDOWN)
## [/codeblock]
## Textures are cached by (name, size, colour). Unknown names render a "?" help icon
## and push an error once, so a typo is visible but never crashes the UI.

const Shapes := preload("res://ui/kit/icon_shapes.gd")
const _HEADER := "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"{c}\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"{o}>"

static var _cache: Dictionary = {}
static var _reported: Dictionary = {}


## Texture of icon [param icon_name], [param size] px square, drawn in [param color].
static func tex(icon_name: StringName, size: int = 24, color: Color = Color.WHITE) -> Texture2D:
	var px := maxi(size, 4)
	var key := "%s|%d|%s" % [icon_name, px, color.to_html()]
	var cached: Texture2D = _cache.get(key)
	if cached != null:
		return cached
	var image := render(icon_name, px, color)
	var texture := ImageTexture.create_from_image(image)
	_cache[key] = texture
	return texture


## Renders the icon to a new [Image] (RGBA8). Used by [method tex] and tests.
static func render(icon_name: StringName, size: int, color: Color) -> Image:
	var svg := svg_source(icon_name, color)
	var image := Image.new()
	var err := image.load_svg_from_string(svg, float(size) / 24.0)
	if err != OK or image.is_empty():
		image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	return image


## Full SVG document for [param icon_name] in [param color].
static func svg_source(icon_name: StringName, color: Color) -> String:
	var body := Shapes.body(icon_name)
	if body.is_empty():
		if not _reported.has(icon_name):
			_reported[icon_name] = true
			push_error("Icons: unknown icon '%s'" % icon_name)
		body = Shapes.body(&"help")
	var hex := "#" + color.to_html(false)
	var opacity := "" if is_equal_approx(color.a, 1.0) else " opacity=\"%.3f\"" % color.a
	return (_HEADER.replace("{o}", opacity) + body + "</svg>").replace("{c}", hex)


## True if [param icon_name] is part of the set.
static func has(icon_name: StringName) -> bool:
	return not Shapes.body(icon_name).is_empty()


## Every icon name in the set.
static func names() -> Array[StringName]:
	return Shapes.names()


## Icon name for a card symbol kind (wire format, DESIGN §3.1).
static func for_symbol(kind: String) -> StringName:
	var icon := StringName(kind)
	return icon if has(icon) else &"info"
