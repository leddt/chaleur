extends RefCounted
## SVG bodies of the Chaleur icon set, drawn on a 24×24 grid.
## Defaults on the root element: no fill, 2 px round strokes in the icon colour.
## The token "{c}" is replaced by the requested colour. Duotone shapes use
## fill-opacity .28 so they read on both dark surfaces and cardboard.
## Authored for this project (see ui/kit/README.md); keep strokes on the grid.

const TINT := "fill=\"{c}\" fill-opacity=\".28\""
const SOLID := "fill=\"{c}\" stroke=\"none\""

const _SNOW_ARM := "<path d=\"M12 2.5v19M9 4.6l3 2.4 3-2.4M9 19.4l3-2.4 3 2.4\"/>"
const _BURST := "M12 1.5L14.6 4.9L18.7 4L18.6 8.2L22.3 10.2L19.5 13.3L21.1 17.2L16.9 17.8L15.6 21.9L12 19.6L8.4 21.9L7.1 17.8L2.9 17.2L4.5 13.3L1.7 10.2L5.4 8.2L5.3 4L9.4 4.9Z"
const _COG := "M19.26 9.77L21.89 10.51L21.89 13.49L19.26 14.23L18.72 15.56L20.04 17.94L17.94 20.04L15.56 18.72L14.23 19.26L13.49 21.89L10.51 21.89L9.77 19.26L8.44 18.72L6.06 20.04L3.96 17.94L5.28 15.56L4.74 14.23L2.11 13.49L2.11 10.51L4.74 9.77L5.28 8.44L3.96 6.06L6.06 3.96L8.44 5.28L9.77 4.74L10.51 2.11L13.49 2.11L14.23 4.74L15.56 5.28L17.94 3.96L20.04 6.06L18.72 8.44Z"
const _HEART := "M12 20C5 15.5 3 12 3 8.8C3 6.2 5 4.5 7.3 4.5C9.3 4.5 11 5.8 12 7.5C13 5.8 14.7 4.5 16.7 4.5C19 4.5 21 6.2 21 8.8C21 12 19 15.5 12 20Z"
const _EYE := "M2.5 12C4.5 8 8 5.5 12 5.5S19.5 8 21.5 12C19.5 16 16 18.5 12 18.5S4.5 16 2.5 12Z"


## Returns the SVG body for [param icon_name], or "" when unknown.
static func body(icon_name: StringName) -> String:
	return _table().get(icon_name, "")


## Every icon name in the set.
static func names() -> Array[StringName]:
	var out: Array[StringName] = []
	for key: StringName in _table():
		out.append(key)
	return out


static var _bodies: Dictionary = {}


static func _table() -> Dictionary:
	if _bodies.is_empty():
		_bodies = _build()
	return _bodies


static func _build() -> Dictionary:
	return {
		# --- Game concepts -----------------------------------------------------
		&"heat": "<path d=\"M12 21.5C8 21.5 5.2 18.8 5.2 15C5.2 11.4 7.8 9.4 9 6.4C10 8.3 11 9.2 12 9.5C12.3 7 12.9 4.6 14.6 2.5C16.1 5.9 18.8 8.5 18.8 13.8C18.8 18.4 16 21.5 12 21.5Z\" %s/><path d=\"M12 21.5C10.2 21.5 9 20.2 9 18.5C9 16.5 10.6 15.5 11.4 13.9C12.2 15.2 15 16.3 15 18.5C15 20.2 13.8 21.5 12 21.5Z\" %s/>" % [TINT, SOLID],
		&"cooldown": _SNOW_ARM + "<g transform=\"rotate(60 12 12)\">" + _SNOW_ARM + "</g><g transform=\"rotate(-60 12 12)\">" + _SNOW_ARM + "</g>",
		&"stress": "<path d=\"%s\" %s/><path d=\"M12 7.5v5.2\"/><circle cx=\"12\" cy=\"16.2\" r=\"1.3\" %s/>" % [_BURST, TINT, SOLID],
		&"reduce_stress": "<path d=\"%s\" %s/><path d=\"M8 12h8\"/>" % [_BURST, TINT],
		&"boost": "<path d=\"M13.5 2L5 13.5H11.5L10.5 22L19 10.5H12.5L13.5 2Z\" %s/>" % TINT,
		&"adrenaline": "<path d=\"%s\" %s/><path d=\"M6.5 12H9.3L10.8 9.6L12.9 14.2L14.3 12H17.5\" stroke-width=\"1.8\"/>" % [_HEART, TINT],
		&"slipstream": "<path d=\"M3 8.5H14A3 3 0 1 0 11 5.5\"/><path d=\"M3 12.5H18.5A3 3 0 1 1 15.5 15.5\"/><path d=\"M3 16.5H9\"/>",
		&"corner": "<path d=\"M4 21V13.5A9.5 9.5 0 0 1 13.5 4H21\"/><path d=\"M10 21V15A4 4 0 0 1 14 11H21\"/><path d=\"M7 21V14.2A6.8 6.8 0 0 1 13.8 7.4H21\" stroke-width=\"1.2\" stroke-dasharray=\"2 2.2\"/>",
		&"discard": "<path d=\"M6 7L7 20.5H17L18 7\" %s/><path d=\"M4 7H20\"/><path d=\"M9.5 7V4.5H14.5V7\"/><path d=\"M10 11V17M14 11V17\"/>" % TINT,
		&"scrap": "<rect x=\"5\" y=\"3\" width=\"14\" height=\"18\" rx=\"2.5\" %s/><path d=\"M9 9L15 15M15 9L9 15\"/>" % TINT,
		&"deck": "<rect x=\"7.5\" y=\"3\" width=\"12.5\" height=\"16.5\" rx=\"2.2\" %s/><path d=\"M4 6.5V18.5A2.5 2.5 0 0 0 6.5 21H15.5\"/>" % TINT,
		&"hand": "<rect x=\"10\" y=\"4\" width=\"10\" height=\"14\" rx=\"2\" transform=\"rotate(14 15 18)\"/><rect x=\"5\" y=\"4\" width=\"10\" height=\"14\" rx=\"2\" transform=\"rotate(-12 10 18)\" %s/>" % TINT,
		&"gear": "<path d=\"M6 5V19M12 5V19M18 5V12M6 12H18\"/><circle cx=\"6\" cy=\"4\" r=\"1.8\" %s/><circle cx=\"12\" cy=\"4\" r=\"1.8\" %s/><circle cx=\"18\" cy=\"4\" r=\"1.8\" %s/><circle cx=\"6\" cy=\"20\" r=\"1.8\" %s/><circle cx=\"12\" cy=\"20\" r=\"1.8\" %s/>" % [SOLID, SOLID, SOLID, SOLID, SOLID],
		&"plus": "<rect x=\"3.5\" y=\"3.5\" width=\"17\" height=\"17\" rx=\"4\" %s/><path d=\"M12 8V16M8 12H16\" stroke-width=\"2.4\"/>" % TINT,
		&"adjust_limit": "<circle cx=\"12\" cy=\"12\" r=\"9\" stroke-width=\"2.6\"/><path d=\"M12 7.5V16.5M9.3 10L12 7.3L14.7 10M9.3 14L12 16.7L14.7 14\" stroke-width=\"1.8\"/>",
		&"salvage": "<path d=\"M4 14V18.5A1.5 1.5 0 0 0 5.5 20H18.5A1.5 1.5 0 0 0 20 18.5V14\"/><path d=\"M12 15V4M7.5 8.5L12 4L16.5 8.5\"/>",
		&"refresh": "<path d=\"M19.5 10.5A8 8 0 0 0 5.4 6.6L4 8.5\"/><path d=\"M4 3.8V8.5H8.7\"/><path d=\"M4.5 13.5A8 8 0 0 0 18.6 17.4L20 15.5\"/><path d=\"M20 20.2V15.5H15.3\"/>",
		&"direct_play": "<rect x=\"3\" y=\"4\" width=\"10\" height=\"15\" rx=\"2\" %s/><path d=\"M14.5 12H21M18 9L21 12L18 15\"/>" % TINT,
		&"accelerate": "<path d=\"M4.5 17.5A8.5 8.5 0 1 1 19.5 17.5\"/><path d=\"M12 14.5L16.5 9\"/><circle cx=\"12\" cy=\"14.5\" r=\"1.8\" %s/><path d=\"M6.8 11.2L5.6 10.5M12 6.5V5.2M17.2 11.2L18.4 10.5\" stroke-width=\"1.6\"/>" % SOLID,
		&"car": "<path d=\"M2.5 15.5V12.8L5.2 11.6L8 7.5H15.5L18.6 11.4L21 12.2V15.5A1 1 0 0 1 20 16.5H3.5A1 1 0 0 1 2.5 15.5Z\" %s/><path d=\"M9 8V11.5H17.5\"/><circle cx=\"7\" cy=\"16.5\" r=\"2.2\" %s/><circle cx=\"17\" cy=\"16.5\" r=\"2.2\" %s/>" % [TINT, SOLID, SOLID],
		&"flag": "<path d=\"M5 21.5V3\"/><path d=\"M5 4H19V14H5\"/><rect x=\"5\" y=\"4\" width=\"4.67\" height=\"5\" %s/><rect x=\"14.33\" y=\"4\" width=\"4.67\" height=\"5\" %s/><rect x=\"9.67\" y=\"9\" width=\"4.67\" height=\"5\" %s/>" % [SOLID, SOLID, SOLID],
		&"trophy": "<path d=\"M7 4H17V9A5 5 0 0 1 7 9Z\" %s/><path d=\"M7 6H4.5V7.5A3 3 0 0 0 7.5 10.5M17 6H19.5V7.5A3 3 0 0 1 16.5 10.5\"/><path d=\"M12 14V17.5M8 20.5H16\"/><path d=\"M9.5 17.5H14.5V20.5H9.5Z\"/>" % TINT,
		&"journal": "<path d=\"M5 4.5A1.5 1.5 0 0 1 6.5 3H19V18H6.5A1.5 1.5 0 0 0 5 19.5Z\" %s/><path d=\"M5 19.5A1.5 1.5 0 0 0 6.5 21H19V18\"/><path d=\"M9 7.5H15M9 11H15\"/>" % TINT,
		&"bot": "<rect x=\"4.5\" y=\"8\" width=\"15\" height=\"11\" rx=\"3\" %s/><path d=\"M12 8V5\"/><circle cx=\"12\" cy=\"3.8\" r=\"1.3\" %s/><circle cx=\"9.3\" cy=\"13\" r=\"1.5\" %s/><circle cx=\"14.7\" cy=\"13\" r=\"1.5\" %s/><path d=\"M2.5 12.5V15M21.5 12.5V15M10 16.3H14\"/>" % [TINT, SOLID, SOLID, SOLID],
		&"human": "<circle cx=\"12\" cy=\"8\" r=\"4\" %s/><path d=\"M4.5 20.5C5.3 16.5 8.3 14.5 12 14.5S18.7 16.5 19.5 20.5\"/>" % TINT,
		&"network": "<circle cx=\"12\" cy=\"12\" r=\"9.5\"/><path d=\"M2.5 12H21.5\"/><path d=\"M12 2.5C14.6 5.2 15.9 8.5 15.9 12S14.6 18.8 12 21.5C9.4 18.8 8.1 15.5 8.1 12S9.4 5.2 12 2.5Z\" %s/>" % TINT,
		# --- Generic UI ---------------------------------------------------------
		&"check": "<path d=\"M4.5 12.5L9.5 17.5L19.5 6.5\" stroke-width=\"2.6\"/>",
		&"cross": "<path d=\"M6 6L18 18M18 6L6 18\" stroke-width=\"2.6\"/>",
		&"lock": "<rect x=\"5\" y=\"10.5\" width=\"14\" height=\"10\" rx=\"2\" %s/><path d=\"M8 10.5V7.5A4 4 0 0 1 16 7.5V10.5\"/><circle cx=\"12\" cy=\"15.5\" r=\"1.4\" %s/>" % [TINT, SOLID],
		&"eye": "<path d=\"%s\"/><circle cx=\"12\" cy=\"12\" r=\"3\" %s/>" % [_EYE, TINT],
		&"eye_off": "<path d=\"%s\"/><circle cx=\"12\" cy=\"12\" r=\"3\" %s/><path d=\"M4 3.5L20 20.5\" stroke-width=\"2.2\"/>" % [_EYE, TINT],
		&"help": "<circle cx=\"12\" cy=\"12\" r=\"9.5\" %s/><path d=\"M9.3 9.3A2.8 2.8 0 1 1 13.2 11.9C12.4 12.3 12 12.9 12 13.8V14.3\"/><circle cx=\"12\" cy=\"17.2\" r=\"1.3\" %s/>" % [TINT, SOLID],
		&"info": "<circle cx=\"12\" cy=\"12\" r=\"9.5\" %s/><path d=\"M12 11V17\"/><circle cx=\"12\" cy=\"7.6\" r=\"1.3\" %s/>" % [TINT, SOLID],
		&"warning": "<path d=\"M12 3.5L21.5 20H2.5Z\" %s/><path d=\"M12 9.5V14\"/><circle cx=\"12\" cy=\"17\" r=\"1.3\" %s/>" % [TINT, SOLID],
		&"menu": "<path d=\"M4 6.5H20M4 12H20M4 17.5H20\"/>",
		&"play": "<path d=\"M7 4.5V19.5L19 12Z\" fill=\"{c}\"/>",
		&"pause": "<rect x=\"6\" y=\"4.5\" width=\"4\" height=\"15\" rx=\"1\" %s/><rect x=\"14\" y=\"4.5\" width=\"4\" height=\"15\" rx=\"1\" %s/>" % [SOLID, SOLID],
		&"fast_forward": "<path d=\"M3.5 5.5V18.5L12 12ZM12 5.5V18.5L20.5 12Z\" fill=\"{c}\"/>",
		&"settings": "<path d=\"%s\" %s/><circle cx=\"12\" cy=\"12\" r=\"3.2\"/>" % [_COG, TINT],
		&"volume": "<path d=\"M4 9.5H7.5L12 5.5V18.5L7.5 14.5H4Z\" %s/><path d=\"M15.5 9A4 4 0 0 1 15.5 15M18.5 6.5A7.5 7.5 0 0 1 18.5 17.5\"/>" % TINT,
		&"arrow_up": "<path d=\"M12 19.5V5M6 11L12 5L18 11\"/>",
		&"arrow_down": "<path d=\"M12 4.5V19M6 13L12 19L18 13\"/>",
		&"arrow_left": "<path d=\"M19.5 12H5M11 6L5 12L11 18\"/>",
		&"arrow_right": "<path d=\"M4.5 12H19M13 6L19 12L13 18\"/>",
	}
