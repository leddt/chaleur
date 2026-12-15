extends RefCounted
## Builds the global Chaleur [Theme] in code: defaults, label/button/panel type
## variations. Form controls live in theme_controls.gd.
##
## Type variations (set [member Control.theme_type_variation]):
## Labels — Title, Heading, Subheading, Eyebrow, Caption, Muted, Stat, BigNumber.
## Buttons — PrimaryButton, SecondaryButton (= default Button), GhostButton,
## DangerButton, IconButton.
## Panels — Surface (= default PanelContainer), Raised, Inset, Glass, ModalPanel,
## Banner, Pill, Keycap.

const Styles := preload("res://ui/theme/theme_styles.gd")
const Controls := preload("res://ui/theme/theme_controls.gd")


## Creates the full theme.
static func build() -> Theme:
	var t := Theme.new()
	t.default_font = Look.FONT_BODY
	t.default_font_size = Look.FS_M
	_labels(t)
	_buttons(t)
	_panels(t)
	Controls.apply(t)
	return t


static func _labels(t: Theme) -> void:
	t.set_color(&"font_color", &"Label", Look.TEXT)
	t.set_color(&"font_shadow_color", &"Label", Color(0, 0, 0, 0))
	t.set_constant(&"line_spacing", &"Label", 1)
	_label_variant(t, &"Title", Look.FONT_DISPLAY, Look.FS_XL, Look.TEXT)
	_label_variant(t, &"Heading", Look.FONT_DISPLAY, Look.FS_L, Look.TEXT)
	_label_variant(t, &"Subheading", Look.FONT_BODY, Look.FS_L, Look.TEXT)
	_label_variant(t, &"Eyebrow", Look.FONT_BODY, Look.FS_XS, Look.TEXT_MUTED)
	_label_variant(t, &"Caption", Look.FONT_BODY_REGULAR, Look.FS_S, Look.TEXT_MUTED)
	_label_variant(t, &"Muted", Look.FONT_BODY, Look.FS_M, Look.TEXT_MUTED)
	_label_variant(t, &"Stat", Look.FONT_DISPLAY, Look.FS_L, Look.MUSTARD)
	_label_variant(t, &"BigNumber", Look.FONT_DISPLAY, Look.FS_HUGE, Look.TEXT)
	# Big display text gets a soft drop shadow so it lifts off the board.
	for variant: StringName in [&"Title", &"BigNumber"]:
		t.set_color(&"font_shadow_color", variant, Color(0, 0, 0, 0.45))
		t.set_constant(&"shadow_offset_y", variant, 2)
		t.set_constant(&"shadow_offset_x", variant, 0)


static func _label_variant(t: Theme, variant: StringName, font: Font, size: int, color: Color) -> void:
	t.set_type_variation(variant, &"Label")
	t.set_font(&"font", variant, font)
	t.set_font_size(&"font_size", variant, size)
	t.set_color(&"font_color", variant, color)


static func _buttons(t: Theme) -> void:
	# Default Button = secondary.
	_button_variant(t, &"Button", Look.SURFACE_HI, Look.SURFACE_LO, Look.TEXT, Look.TEXT)
	_button_variant(t, &"SecondaryButton", Look.SURFACE_HI, Look.SURFACE_LO, Look.TEXT, Look.TEXT)
	_button_variant(t, &"PrimaryButton", Look.MUSTARD, Look.MUSTARD.darkened(0.42),
		Look.TEXT_ON_LIGHT, Look.TEXT_ON_LIGHT)
	_button_variant(t, &"DangerButton", Look.DANGER, Look.DANGER.darkened(0.45), Look.TEXT, Look.TEXT)
	_ghost(t, &"GhostButton", 14.0, 8.0)
	_ghost(t, &"IconButton", 8.0, 8.0)
	t.set_font_size(&"font_size", &"PrimaryButton", Look.FS_L)


static func _button_variant(t: Theme, variant: StringName, fill: Color, lip: Color,
		text: Color, hover_text: Color) -> void:
	if variant != &"Button":
		t.set_type_variation(variant, &"Button")
	var radius := Look.RADIUS_M
	t.set_stylebox(&"normal", variant, Styles.key(fill, lip, radius))
	t.set_stylebox(&"hover", variant, Styles.key(fill.lightened(0.1), lip, radius))
	t.set_stylebox(&"pressed", variant, Styles.key_pressed(fill.darkened(0.08), lip, radius))
	t.set_stylebox(&"hover_pressed", variant, Styles.key_pressed(fill, lip, radius))
	var disabled := Styles.key(Look.SURFACE, Look.SURFACE_LO, radius)
	t.set_stylebox(&"disabled", variant, disabled)
	t.set_stylebox(&"focus", variant, Styles.focus_ring())
	t.set_font(&"font", variant, Look.FONT_BODY)
	t.set_font_size(&"font_size", variant, Look.FS_M)
	t.set_color(&"font_color", variant, text)
	t.set_color(&"font_hover_color", variant, hover_text)
	t.set_color(&"font_pressed_color", variant, text)
	t.set_color(&"font_hover_pressed_color", variant, text)
	t.set_color(&"font_focus_color", variant, text)
	t.set_color(&"font_disabled_color", variant, Look.TEXT_FAINT)
	t.set_color(&"icon_normal_color", variant, text)
	t.set_color(&"icon_hover_color", variant, hover_text)
	t.set_color(&"icon_pressed_color", variant, text)
	t.set_color(&"icon_hover_pressed_color", variant, text)
	t.set_color(&"icon_focus_color", variant, text)
	t.set_color(&"icon_disabled_color", variant, Look.TEXT_FAINT)
	t.set_constant(&"h_separation", variant, 8)
	t.set_constant(&"icon_max_width", variant, 22)


static func _ghost(t: Theme, variant: StringName, pad_h: float, pad_v: float) -> void:
	t.set_type_variation(variant, &"Button")
	var radius := Look.RADIUS_M
	var clear := Styles.box(Color(1, 1, 1, 0), radius, 0, Color.TRANSPARENT, pad_h, pad_v)
	t.set_stylebox(&"normal", variant, clear)
	t.set_stylebox(&"hover", variant, Styles.box(Color(1, 1, 1, 0.07), radius, 0, Color.TRANSPARENT, pad_h, pad_v))
	t.set_stylebox(&"pressed", variant, Styles.box(Color(1, 1, 1, 0.12), radius, 0, Color.TRANSPARENT, pad_h, pad_v))
	t.set_stylebox(&"hover_pressed", variant, Styles.box(Color(1, 1, 1, 0.12), radius, 0, Color.TRANSPARENT, pad_h, pad_v))
	t.set_stylebox(&"disabled", variant, clear)
	t.set_stylebox(&"focus", variant, Styles.focus_ring(Look.TEXT, radius + 2))
	t.set_font(&"font", variant, Look.FONT_BODY)
	t.set_font_size(&"font_size", variant, Look.FS_M)
	t.set_color(&"font_color", variant, Look.TEXT_MUTED)
	t.set_color(&"font_hover_color", variant, Look.TEXT)
	t.set_color(&"font_pressed_color", variant, Look.MUSTARD)
	t.set_color(&"font_hover_pressed_color", variant, Look.MUSTARD)
	t.set_color(&"font_focus_color", variant, Look.TEXT)
	t.set_color(&"font_disabled_color", variant, Look.TEXT_FAINT)
	t.set_color(&"icon_normal_color", variant, Look.TEXT_MUTED)
	t.set_color(&"icon_hover_color", variant, Look.TEXT)
	t.set_color(&"icon_pressed_color", variant, Look.MUSTARD)
	t.set_color(&"icon_hover_pressed_color", variant, Look.MUSTARD)
	t.set_color(&"icon_focus_color", variant, Look.TEXT)
	t.set_color(&"icon_disabled_color", variant, Look.TEXT_FAINT)
	t.set_constant(&"h_separation", variant, 8)


static func _panels(t: Theme) -> void:
	var surface := Styles.surface()
	t.set_stylebox(&"panel", &"PanelContainer", surface)
	t.set_stylebox(&"panel", &"Panel", surface)
	_panel_variant(t, &"Surface", surface)
	var raised := Styles.surface(Look.SURFACE_HI, Look.RADIUS_L, 16.0)
	Styles.with_shadow(raised, 22, 0.55, Vector2(0, 10))
	_panel_variant(t, &"Raised", raised)
	_panel_variant(t, &"Inset", Styles.inset(Look.SURFACE_LO, Look.RADIUS_M, 12.0, 10.0))
	var glass := Styles.box(Color(Look.SURFACE_LO, 0.86), Look.RADIUS_L, 1, Color(1, 1, 1, 0.08), 16.0, 12.0)
	_panel_variant(t, &"Glass", Styles.with_shadow(glass, 18, 0.35, Vector2(0, 6)))
	var modal := Styles.surface(Look.SURFACE, Look.RADIUS_L, 28.0)
	modal.border_width_top = 4
	modal.border_color = Look.MUSTARD
	_panel_variant(t, &"ModalPanel", Styles.with_shadow(modal, 40, 0.6, Vector2(0, 16)))
	var banner := Styles.box(Color(Look.INK, 0.94), Look.RADIUS_M, 0, Color.TRANSPARENT, 28.0, 14.0)
	banner.border_width_left = 6
	banner.border_color = Look.MUSTARD
	_panel_variant(t, &"Banner", Styles.with_shadow(banner, 24, 0.5, Vector2(0, 8)))
	_panel_variant(t, &"Pill", Styles.box(Look.SURFACE_HI, 99, 0, Color.TRANSPARENT, 10.0, 3.0))
	var keycap := Styles.box(Color(0, 0, 0, 0.22), 5, 1, Color(1, 1, 1, 0.22), 5.0, 0.0)
	keycap.border_width_bottom = 2
	_panel_variant(t, &"Keycap", keycap)
	t.set_stylebox(&"panel", &"TooltipPanel", Styles.with_shadow(
		Styles.box(Look.INK, Look.RADIUS_S, 1, Look.LINE, 12.0, 8.0), 12, 0.5, Vector2(0, 4)))


static func _panel_variant(t: Theme, variant: StringName, sb: StyleBox) -> void:
	t.set_type_variation(variant, &"PanelContainer")
	t.set_stylebox(&"panel", variant, sb)
