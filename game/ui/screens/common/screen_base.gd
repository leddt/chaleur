extends Control
## Shared frame of the menu-side screens: backdrop, header (back button with
## Échap, title, eyebrow, optional right-side actions), kerb accent and a
## padded body. Subclasses override [method _build] (fill [member body]) and
## may override [method _go_back].
##
## [codeblock]
## extends "res://ui/screens/common/screen_base.gd"
## func _build() -> void:
##     header_title = Txt.UI.SETTINGS_TITLE
##     body.add_child(...)
## [/codeblock]

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const ScreenMusic := preload("res://ui/screens/common/screen_music.gd")
const HEADER_HEIGHT := 64.0
const BODY_MARGIN := 28

## Header title (set in _build, before the header is filled).
var header_title := ""
## Small caps line above the title ("" = none).
var header_eyebrow := ""
## Music context set on enter ("" = leave the music as is).
var music_context: StringName = &"menu"
## Song played on enter ("" = keep the current song, only switch the context).
## Race-side screens use ScreenMusic.race_song().
var music_song: StringName = MusicCatalog.MAIN_THEME
## Content area (fill it in _build).
var body: MarginContainer
## Right side of the header (extra buttons).
var header_actions: HBoxContainer
var back_button: KitButton

var _title_label: Label
var _eyebrow_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(KitBackdrop.new())
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override(&"separation", 0)
	add_child(col)
	col.add_child(_make_header())
	var kerb := KitKerb.new()
	kerb.custom_minimum_size = Vector2(0, 5)
	kerb.stripe_width = 10.0
	kerb.slant = 5.0
	col.add_child(kerb)
	body = MarginContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right", "top", "bottom"]:
		body.add_theme_constant_override("margin_" + side, BODY_MARGIN)
	body.add_theme_constant_override(&"margin_top", 22)
	col.add_child(body)
	_build()
	_title_label.text = header_title
	_eyebrow_label.text = header_eyebrow.to_upper()
	_eyebrow_label.visible = header_eyebrow != ""
	if music_context != &"":
		ScreenMusic.play(music_song, music_context)
	_entered()


## Override: fill [member body], set [member header_title].
func _build() -> void:
	pass


## Override: called after the screen is built (focus, animations).
func _entered() -> void:
	pass


## Back button / Échap. Default: previous route, else the main menu.
func _go_back() -> void:
	if Router.is_busy():
		return
	if Router.can_go_back():
		Router.back()
	else:
		Router.go(&"main_menu")


func set_header(title: String, eyebrow: String = "") -> void:
	header_title = title
	header_eyebrow = eyebrow
	if _title_label != null:
		_title_label.text = title
		_eyebrow_label.text = eyebrow.to_upper()
		_eyebrow_label.visible = eyebrow != ""


## Route parameters (Router.params()).
func route_params() -> Dictionary:
	return Router.params()


func _make_header() -> Control:
	var bar := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Look.INK, 0.92)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	bar.add_theme_stylebox_override(&"panel", sb)
	bar.custom_minimum_size = Vector2(0, HEADER_HEIGHT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	bar.add_child(row)
	back_button = KitButton.make(Txt.UI.BACK, KitButton.Variant.GHOST, &"arrow_left", "Échap")
	back_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_button.press_cue = &"ui_back"
	back_button.pressed.connect(_go_back)
	row.add_child(back_button)
	var titles := VBoxContainer.new()
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	titles.add_theme_constant_override(&"separation", -2)
	row.add_child(titles)
	_eyebrow_label = Label.new()
	_eyebrow_label.theme_type_variation = &"Eyebrow"
	titles.add_child(_eyebrow_label)
	_title_label = Label.new()
	_title_label.theme_type_variation = &"Heading"
	_title_label.add_theme_font_size_override(&"font_size", Look.FS_XL)
	titles.add_child(_title_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	header_actions = HBoxContainer.new()
	header_actions.add_theme_constant_override(&"separation", 8)
	header_actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(header_actions)
	var logo := HBoxContainer.new()
	logo.add_theme_constant_override(&"separation", 6)
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var flame := TextureRect.new()
	flame.texture = Icons.tex(&"heat", 24, Look.HEAT)
	flame.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	logo.add_child(flame)
	var name_label := Label.new()
	name_label.text = Txt.UI.APP_TITLE
	name_label.theme_type_variation = &"Heading"
	name_label.add_theme_font_size_override(&"font_size", Look.FS_M)
	name_label.add_theme_color_override(&"font_color", Look.TEXT_MUTED)
	logo.add_child(name_label)
	row.add_child(logo)
	return bar

