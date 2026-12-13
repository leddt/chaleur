extends Node
## Visual identity of Chaleur: palette, player colours, typography, motion
## timings, and the global [Theme] (built in code, applied to the root window).
##
## Every colour shown on screen should come from here. Semantic colours
## (Chaleur, Refroidissement, Stress…) never double as player colours.
## Theme type variations are listed in [code]ui/kit/README.md[/code].

const ThemeBuilder := preload("res://ui/theme/theme_builder.gd")

# --- Surfaces (dark asphalt, from deepest to highest) ---------------------------
const BG := Color("0d0f12")
const ASPHALT := Color("1b1d21")
const SURFACE_LO := Color("15171b")
const SURFACE := Color("202329")
const SURFACE_HI := Color("2a2e35")
const SURFACE_TOP := Color("353a43")
const LINE := Color("3b4049")
const LINE_SOFT := Color("2c3037")
const INK := Color("17181b")
const SCRIM := Color(0.03, 0.035, 0.045, 0.72)

# --- Printed cardboard (cards, light surfaces) ---------------------------------
const CARDBOARD := Color("e4dcc8")
const CARDBOARD_DARK := Color("c9bfa8")
const CARDBOARD_EDGE := Color("a89d84")

# --- Text ----------------------------------------------------------------------
const TEXT := Color("f1ebdd")
const TEXT_MUTED := Color("aaa496")
const TEXT_FAINT := Color("74706a")
const TEXT_ON_LIGHT := Color("1c1d20")
const TEXT_ON_LIGHT_MUTED := Color("5d584d")

# --- Brand accents (v1 identity) ----------------------------------------------
const RACE_RED := Color("c8372a")
const MUSTARD := Color("eaa519")
const FUEL_BLUE := Color("1f4e6b")
const KERB_WHITE := Color("efe7d4")
const PRIMARY := MUSTARD

# --- Semantic ------------------------------------------------------------------
const HEAT := Color("ff5b1f")
const COOLDOWN := Color("3cc8ea")
const STRESS := Color("a174ff")
const WARNING := Color("f4b62e")
const SUCCESS := Color("4cc98d")
const DANGER := Color("ec4b4f")
const INFO := Color("6fa8ff")
const BOOST := Color("ff8f3a")
const ADRENALINE := Color("ff4d78")
const SLIPSTREAM := Color("b5e65a")
const SELECTION := MUSTARD

# --- Typography ----------------------------------------------------------------
const FONT_DISPLAY: FontFile = preload("res://assets/fonts/ArchivoBlack-Regular.ttf")
const FONT_BODY: FontFile = preload("res://assets/fonts/BarlowCondensed-Medium.ttf")
const FONT_BODY_REGULAR: FontFile = preload("res://assets/fonts/BarlowCondensed-Regular.ttf")

## Font size scale (pixels at the 1280×720 base viewport). Nothing goes below 14.
const FS_XS := 14
const FS_S := 16
const FS_M := 18
const FS_L := 22
const FS_XL := 28
const FS_XXL := 40
const FS_HUGE := 64

# --- Shape ---------------------------------------------------------------------
const RADIUS_S := 6
const RADIUS_M := 10
const RADIUS_L := 16

# --- Motion (seconds, before the animation-speed setting) ----------------------
const T_FAST := 0.12
const T_MED := 0.24
const T_SLOW := 0.45

const _PLAYER_COLORS: Array[Color] = [
	Color("3d74f2"), # Bleu
	Color("25ad66"), # Vert
	Color("ee4f9f"), # Rose
	Color("eef1f5"), # Blanc
	Color("8a9bb4"), # Acier
	Color("b58550"), # Bronze
]
const _PLAYER_COLOR_NAMES: Array[String] = ["Bleu", "Vert", "Rose", "Blanc", "Acier", "Bronze"]

## Global theme built at startup; also usable on sub-trees (e.g. tests, demo).
var theme: Theme


func _ready() -> void:
	theme = ThemeBuilder.build()
	# Merging into the default theme also reaches controls under CanvasLayers
	# (toasts, banners, HUD layers) where root-window propagation stops.
	ThemeDB.get_default_theme().merge_with(theme)
	ThemeDB.fallback_font = FONT_BODY
	get_tree().root.theme = theme


## Number of distinct seat colours.
static func player_color_count() -> int:
	return _PLAYER_COLORS.size()


## Seat colour for colour index [param index] (wraps around).
static func player_color(index: int) -> Color:
	return _PLAYER_COLORS[posmod(index, _PLAYER_COLORS.size())]


## French name of the seat colour (for setup screens).
static func player_color_name(index: int) -> String:
	return _PLAYER_COLOR_NAMES[posmod(index, _PLAYER_COLOR_NAMES.size())]


## Readable text colour to draw on top of [param background].
static func text_on(background: Color) -> Color:
	return TEXT_ON_LIGHT if background.get_luminance() > 0.55 else TEXT


## Engine-heat ramp: 0.0 = cold/safe (cyan) → 0.5 warning (mustard) → 1.0 danger.
static func heat_ramp(ratio: float) -> Color:
	var r := clampf(ratio, 0.0, 1.0)
	if r < 0.5:
		return COOLDOWN.lerp(WARNING, r / 0.5)
	return WARNING.lerp(HEAT, (r - 0.5) / 0.5)


## Accent colour of a card symbol kind (wire-format string, DESIGN §3.1).
static func symbol_color(kind: String) -> Color:
	match kind:
		"heat":
			return HEAT
		"cooldown":
			return COOLDOWN
		"slipstream":
			return SLIPSTREAM
		"reduce_stress":
			return STRESS
		"plus":
			return MUSTARD
		"scrap", "adjust_limit":
			return DANGER
		"accelerate":
			return BOOST
		_:
			return INFO


## Hex string ("#rrggbb") for BBCode colour tags.
static func hex(color: Color) -> String:
	return "#" + color.to_html(false)


## Scales a gameplay animation duration by the player's animation-speed
## setting ([code]Settings.anim_speed[/code]: 1.0, 1.6…, 0 or "instant" = no animation).
## Pure UI micro-interactions (hover) should not use this.
func motion(base_seconds: float) -> float:
	var settings := get_node_or_null(^"/root/Settings")
	if settings == null:
		return base_seconds
	var speed: Variant = settings.get(&"anim_speed")
	if speed is float or speed is int:
		var s := float(speed)
		return 0.0 if s <= 0.0 else base_seconds / s
	if speed is String or speed is StringName:
		return 0.0 if String(speed) == "instant" else base_seconds
	return base_seconds
