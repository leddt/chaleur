class_name TrackGround
extends RefCounted

## Ground (board background) themes, from the document field `ground_theme`.
## Pure data: the board renderer feeds a Preset to its ground shader.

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

	var base: Color
	var accent: Color
	var vein: Color
	var pattern_scale: float
	var contrast: float
	var vein_strength: float
	var grit: float

	func _init(
		p_base: Color, p_accent: Color, p_vein: Color, p_scale: float,
		p_contrast: float, p_vein_strength: float, p_grit: float
	) -> void:
		base = p_base
		accent = p_accent
		vein = p_vein
		pattern_scale = p_scale
		contrast = p_contrast
		vein_strength = p_vein_strength
		grit = p_grit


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
				Color(0.34, 0.26, 0.20), Color(0.46, 0.36, 0.27), Color(0.22, 0.16, 0.12),
				16.0, 0.58, 0.45, 0.35)
		SAND:
			return Preset.new(
				Color(0.78, 0.70, 0.52), Color(0.88, 0.81, 0.62), Color(0.62, 0.52, 0.36),
				12.0, 0.42, 0.28, 0.55)
		SNOW:
			return Preset.new(
				Color(0.86, 0.89, 0.92), Color(0.96, 0.97, 0.98), Color(0.68, 0.74, 0.80),
				11.0, 0.35, 0.22, 0.12)
		ROCK:
			return Preset.new(
				Color(0.38, 0.38, 0.40), Color(0.52, 0.51, 0.50), Color(0.24, 0.23, 0.22),
				18.0, 0.68, 0.55, 0.48)
		_:
			return Preset.new(
				Color(0.16, 0.28, 0.20), Color(0.28, 0.42, 0.30), Color(0.10, 0.18, 0.13),
				14.0, 0.55, 0.38, 0.18)
