class_name TrackGround
extends RefCounted

## Ground (board background) themes, from the document field `ground_theme`.
## Pure data: the board renderer feeds a Preset to its ground shader (flat
## printed field). Tuned against the UI: light themes stay well below the
## cream cards (no glare), every theme separates clearly from the asphalt.

const GRASS := "grass"
const DIRT := "dirt"
const SAND := "sand"
const SNOW := "snow"
const ROCK := "rock"
const DEFAULT_THEME := GRASS
const THEMES: Array[String] = [GRASS, DIRT, SAND, SNOW, ROCK]


## Shader parameters of one theme.
class Preset:
	extends RefCounted

	## Field colour, lighter tone (drift and apron), edge falloff colour.
	var base: Color
	var accent: Color
	var vein: Color
	## Strength of the broad, smooth tonal drift (0..1).
	var contrast: float
	## How much the field lightens toward the road (0..1).
	var apron: float
	## Drop-shadow strength (light grounds need a touch more to read).
	var shadow: float
	## Paper tooth amount (tiny, faded out before pixel size).
	var tooth: float

	func _init(
		p_base: Color, p_accent: Color, p_vein: Color,
		p_contrast: float, p_apron: float, p_shadow: float, p_tooth: float
	) -> void:
		base = p_base
		accent = p_accent
		vein = p_vein
		contrast = p_contrast
		apron = p_apron
		shadow = p_shadow
		tooth = p_tooth


## Known theme id, or DEFAULT_THEME.
static func normalize(theme_id: String) -> String:
	var id := theme_id.strip_edges().to_lower()
	return id if id in THEMES else DEFAULT_THEME


static func from_document(data: Dictionary) -> String:
	return normalize(str(data.get("ground_theme", DEFAULT_THEME)))


static func preset(theme_id: String) -> Preset:
	match normalize(theme_id):
		DIRT:
			return Preset.new(
				Color(0.40, 0.29, 0.20), Color(0.51, 0.39, 0.28), Color(0.25, 0.18, 0.13),
				0.55, 0.55, 0.42, 0.012)
		SAND:
			return Preset.new(
				Color(0.70, 0.61, 0.45), Color(0.78, 0.69, 0.52), Color(0.55, 0.46, 0.33),
				0.45, 0.45, 0.48, 0.010)
		SNOW:
			return Preset.new(
				Color(0.67, 0.71, 0.76), Color(0.75, 0.78, 0.82), Color(0.50, 0.56, 0.63),
				0.40, 0.45, 0.50, 0.008)
		ROCK:
			return Preset.new(
				Color(0.50, 0.46, 0.41), Color(0.59, 0.55, 0.49), Color(0.34, 0.31, 0.28),
				0.60, 0.50, 0.44, 0.014)
		_:
			return Preset.new(
				Color(0.16, 0.28, 0.20), Color(0.28, 0.42, 0.30), Color(0.10, 0.18, 0.13),
				0.55, 0.55, 0.40, 0.012)
