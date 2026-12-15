class_name TrackStyle
extends RefCounted

## Track colours from the document `colors` block (v1 TrackColors + TrackAsphalt).
## When `asphalt.grain_locked` is true (default), the grain colours are derived
## from the base colour and stored values are ignored.

const DEFAULT_ASPHALT := Color(0.28, 0.29, 0.31)
const DEFAULT_GRAIN_DARK := Color(0.24, 0.25, 0.26)
const DEFAULT_GRAIN_LIGHT := Color(0.31, 0.32, 0.34)
const DEFAULT_RACE_LINE := Color(0.58, 0.59, 0.62)
const DEFAULT_KERB_A := Color(0.753, 0.224, 0.169)
const DEFAULT_KERB_B := Color(0.863, 0.827, 0.745)
const DEFAULT_CENTERLINE := Color(0.95, 0.95, 0.97)
const DEFAULT_START_LINE := Color(0.9, 0.15, 0.12)
const DEFAULT_CORNER_LINE := Color(0.2, 0.85, 0.35)
const DEFAULT_SPACE_EDGE := Color(0.05, 0.05, 0.06, 0.95)
const DEFAULT_VEGETATION_A := Color(0.336, 0.492, 0.374)
const DEFAULT_VEGETATION_B := Color(0.216, 0.357, 0.241)

const GRAIN_DARKEN := 0.14
const GRAIN_LIGHTEN := 0.055
const EDGE_DARKEN := 0.35

var asphalt: Color = DEFAULT_ASPHALT
var grain_dark: Color = DEFAULT_GRAIN_DARK
var grain_light: Color = DEFAULT_GRAIN_LIGHT
var grain_locked: bool = true
var race_line: Color = DEFAULT_RACE_LINE
var kerb_a: Color = DEFAULT_KERB_A
var kerb_b: Color = DEFAULT_KERB_B
var centerline: Color = DEFAULT_CENTERLINE
var start_line: Color = DEFAULT_START_LINE
var corner_line: Color = DEFAULT_CORNER_LINE
## Space separator colour (alpha preserved).
var space_edge: Color = DEFAULT_SPACE_EDGE
var vegetation_a: Color = DEFAULT_VEGETATION_A
var vegetation_b: Color = DEFAULT_VEGETATION_B


## Reads the style of a whole track document (missing keys keep defaults).
static func from_document(data: Dictionary) -> TrackStyle:
	var style := TrackStyle.new()
	var colors_raw: Variant = data.get("colors", {})
	var colors: Dictionary = colors_raw if colors_raw is Dictionary else {}
	style._read_asphalt(data, colors)
	style.race_line = color_from_variant(colors.get("race_line"), DEFAULT_RACE_LINE)
	style.centerline = color_from_variant(colors.get("centerline"), DEFAULT_CENTERLINE)
	style.start_line = color_from_variant(colors.get("start_line"), DEFAULT_START_LINE)
	style.corner_line = color_from_variant(colors.get("corner_line"), DEFAULT_CORNER_LINE)
	style.space_edge = _color_with_alpha(colors.get("space_edge"), DEFAULT_SPACE_EDGE)
	var kerbs: Variant = colors.get("kerbs")
	if kerbs is Dictionary:
		style.kerb_a = color_from_variant(kerbs.get("a"), DEFAULT_KERB_A)
		style.kerb_b = color_from_variant(kerbs.get("b"), DEFAULT_KERB_B)
	var vegetation: Variant = colors.get("vegetation")
	if vegetation is Dictionary:
		style.vegetation_a = color_from_variant(vegetation.get("a"), DEFAULT_VEGETATION_A)
		style.vegetation_b = color_from_variant(vegetation.get("b"), DEFAULT_VEGETATION_B)
	return style


## The document `colors` block (v1 layout; components snapped to 1e-4,
## grain colours re-derived when locked).
func to_colors_document() -> Dictionary:
	var dark := derive_dark(asphalt) if grain_locked else grain_dark
	var light := derive_light(asphalt) if grain_locked else grain_light
	return {
		"asphalt": {
			"base": color_to_array(asphalt), "grain_dark": color_to_array(dark),
			"grain_light": color_to_array(light), "grain_locked": grain_locked,
		},
		"race_line": color_to_array(race_line),
		"centerline": color_to_array(centerline),
		"start_line": color_to_array(start_line),
		"corner_line": color_to_array(corner_line),
		"space_edge": color_to_array(space_edge, true),
		"kerbs": {"a": color_to_array(kerb_a), "b": color_to_array(kerb_b)},
		"vegetation": {"a": color_to_array(vegetation_a), "b": color_to_array(vegetation_b)},
	}


## `[r, g, b]` (or with alpha) snapped to 1e-4, as v1 writes colours.
static func color_to_array(c: Color, with_alpha: bool = false) -> Array:
	var out: Array = [snappedf(c.r, 0.0001), snappedf(c.g, 0.0001), snappedf(c.b, 0.0001)]
	if with_alpha:
		out.append(snappedf(c.a, 0.0001))
	return out


## Grain colour derived from a base asphalt colour.
static func derive_dark(base: Color) -> Color:
	return _opaque(base.darkened(GRAIN_DARKEN))


static func derive_light(base: Color) -> Color:
	return _opaque(base.lightened(GRAIN_LIGHTEN))


## Dark lip drawn along the outer road edge.
func asphalt_edge() -> Color:
	return _opaque(asphalt.darkened(EDGE_DARKEN))


## Parses `[r, g, b(, a)]`, a Color or a colour string; alpha forced to 1.
static func color_from_variant(value: Variant, fallback: Color) -> Color:
	if value is Color:
		return _opaque(value)
	if value is Array and (value as Array).size() >= 3:
		return Color(float(value[0]), float(value[1]), float(value[2]))
	if value is String:
		return _opaque(Color(value as String))
	return fallback


func _read_asphalt(data: Dictionary, colors: Dictionary) -> void:
	var raw: Variant = colors.get("asphalt", {})
	var block: Dictionary = raw if raw is Dictionary else {}
	# Legacy flat keys (before the `colors` block existed).
	if block.is_empty() and data.has("asphalt_color"):
		block = {
			"base": data.get("asphalt_color"),
			"grain_dark": data.get("asphalt_grain_dark"),
			"grain_light": data.get("asphalt_grain_light"),
			"grain_locked": data.get("asphalt_grain_locked", true),
		}
	asphalt = color_from_variant(block.get("base"), DEFAULT_ASPHALT)
	grain_locked = bool(block.get("grain_locked", true))
	if grain_locked:
		grain_dark = derive_dark(asphalt)
		grain_light = derive_light(asphalt)
	else:
		grain_dark = color_from_variant(block.get("grain_dark"), DEFAULT_GRAIN_DARK)
		grain_light = color_from_variant(block.get("grain_light"), DEFAULT_GRAIN_LIGHT)


static func _color_with_alpha(value: Variant, fallback: Color) -> Color:
	var c := color_from_variant(value, fallback)
	if value is Array and (value as Array).size() >= 4:
		c.a = float(value[3])
	elif value is Color:
		c.a = (value as Color).a
	else:
		c.a = fallback.a
	return c


static func _opaque(c: Color) -> Color:
	return Color(c.r, c.g, c.b, 1.0)
