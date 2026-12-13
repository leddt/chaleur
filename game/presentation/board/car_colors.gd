class_name CarColors
extends RefCounted

## Player (seat) colours for car bodies. Single source of truth is
## Look.player_color (ui/theme/look.gd); this wrapper keeps the board usable
## without the autoload (tests, demo).

const _Look := preload("res://ui/theme/look.gd")


## Colour of seat `index` (wraps).
static func color(index: int) -> Color:
	return _Look.player_color(index)


## Readable ink (dark or light) to draw on top of a body colour.
static func ink_on(body: Color) -> Color:
	return Color("17181b") if body.get_luminance() > 0.45 else Color("f4f1e8")
