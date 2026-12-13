class_name CarColors
extends RefCounted

## Player (seat) colours for car bodies: delegates to Palette.player_color
## (ui/theme/look.gd, the class of the Look autoload), the single source.

## Colour of seat `index` (wraps).
static func color(index: int) -> Color:
	return Palette.player_color(index)
