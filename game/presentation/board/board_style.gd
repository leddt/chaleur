class_name BoardStyle
extends RefCounted

## Visual constants of the board renderer (sizes in world units unless noted)
## and the fonts it draws with.

## Car footprint length / width (world units, body + wheels + wings). A space
## is ~37 long, spots ~25 apart.
const CAR_LENGTH := 34.0
const CAR_WIDTH := 16.0

## Semantic popup colours.
const OK_COLOR := Color("3fb56b")
const WARN_COLOR := Color("e8a317")
const DANGER_COLOR := Color("e2522f")
const INK := Color("17181b")
const PAPER := Color("f4f1e8")
const SHADOW := Color(0.0, 0.0, 0.0, 0.32)

## Speed-limit sign.
const BADGE_RING := Color("c62f2a")

const _DISPLAY_FONT := preload("res://assets/fonts/ArchivoBlack-Regular.ttf")
const _BODY_FONT := preload("res://assets/fonts/BarlowCondensed-Medium.ttf")

static var _display: FontFile
static var _body: FontFile


## Archivo Black with MSDF rendering (stays crisp under board zoom).
static func display_font() -> Font:
	if _display == null:
		_display = _msdf(_DISPLAY_FONT)
	return _display


## Barlow Condensed with MSDF rendering.
static func body_font() -> Font:
	if _body == null:
		_body = _msdf(_BODY_FONT)
	return _body


## Draws `text` centred on `center` (vertical centre of the line box).
static func draw_centered_text(
	canvas: CanvasItem, font: Font, center: Vector2, text: String, size: int, color: Color
) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var baseline := center.y + (font.get_ascent(size) - font.get_descent(size)) * 0.5
	canvas.draw_string(font, Vector2(center.x - width * 0.5, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


static func _msdf(source: FontFile) -> FontFile:
	var f := source.duplicate() as FontFile
	f.multichannel_signed_distance_field = true
	f.msdf_pixel_range = 8
	f.msdf_size = 48
	return f


## WCAG contrast ratio of two colours (1 = same brightness, 21 = black/white).
static func contrast(a: Color, b: Color) -> float:
	var la := a.get_luminance()
	var lb := b.get_luminance()
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)
