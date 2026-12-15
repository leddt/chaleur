extends RefCounted
## Theme entries for form and utility controls: LineEdit, SpinBox, OptionButton,
## PopupMenu, CheckBox, CheckButton (toggle), sliders, scroll bars, ItemList,
## ProgressBar, TabBar, separators, RichTextLabel, tooltips, windows/dialogs.

const Styles := preload("res://ui/theme/theme_styles.gd")


## Adds every form/utility control style to [param t].
static func apply(t: Theme) -> void:
	_line_edit(t)
	_spin_box(t)
	_option_button(t)
	_popup_menu(t)
	_check_box(t)
	_check_button(t)
	_sliders(t)
	_scroll_bars(t)
	_item_list(t)
	_progress_bar(t)
	_tabs(t)
	_separators(t)
	_rich_text(t)
	_tooltip(t)
	_windows(t)


static func _line_edit(t: Theme) -> void:
	t.set_stylebox(&"normal", &"LineEdit", Styles.inset(Look.SURFACE_LO, Look.RADIUS_S, 12.0, 8.0))
	var focus := Styles.inset(Look.SURFACE_LO, Look.RADIUS_S, 12.0, 8.0)
	focus.set_border_width_all(2)
	focus.border_color = Look.MUSTARD
	t.set_stylebox(&"focus", &"LineEdit", focus)
	t.set_stylebox(&"read_only", &"LineEdit", Styles.inset(Look.SURFACE, Look.RADIUS_S, 12.0, 8.0))
	t.set_font_size(&"font_size", &"LineEdit", Look.FS_M)
	t.set_color(&"font_color", &"LineEdit", Look.TEXT)
	t.set_color(&"font_placeholder_color", &"LineEdit", Look.TEXT_FAINT)
	t.set_color(&"font_uneditable_color", &"LineEdit", Look.TEXT_MUTED)
	t.set_color(&"caret_color", &"LineEdit", Look.MUSTARD)
	t.set_color(&"selection_color", &"LineEdit", Color(Look.MUSTARD, 0.35))
	t.set_color(&"font_selected_color", &"LineEdit", Look.TEXT)
	t.set_constant(&"caret_width", &"LineEdit", 2)


static func _spin_box(t: Theme) -> void:
	var up := _chevron_svg(true)
	var down := _chevron_svg(false)
	for state: String in ["", "_hover", "_pressed"]:
		var c := Look.MUSTARD if state != "" else Look.TEXT_MUTED
		t.set_icon(StringName("up" + state), &"SpinBox", Styles.svg_texture(up.replace("{c}", Styles.svg_hex(c))))
		t.set_icon(StringName("down" + state), &"SpinBox", Styles.svg_texture(down.replace("{c}", Styles.svg_hex(c))))
	var faint := Styles.svg_hex(Look.TEXT_FAINT)
	t.set_icon(&"up_disabled", &"SpinBox", Styles.svg_texture(up.replace("{c}", faint)))
	t.set_icon(&"down_disabled", &"SpinBox", Styles.svg_texture(down.replace("{c}", faint)))
	var clear := StyleBoxEmpty.new()
	var hover := Styles.box(Color(1, 1, 1, 0.06), Look.RADIUS_S, 0, Color.TRANSPARENT, 4.0, 2.0)
	for part: String in ["up", "down"]:
		t.set_stylebox(StringName(part + "_background"), &"SpinBox", clear)
		t.set_stylebox(StringName(part + "_background_hovered"), &"SpinBox", hover)
		t.set_stylebox(StringName(part + "_background_pressed"), &"SpinBox", hover)
		t.set_stylebox(StringName(part + "_background_disabled"), &"SpinBox", clear)
	t.set_constant(&"buttons_width", &"SpinBox", 22)
	t.set_constant(&"field_and_buttons_separation", &"SpinBox", 2)


static func _chevron_svg(up: bool) -> String:
	var path := "M4 10L8 6L12 10" if up else "M4 6L8 10L12 6"
	return "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"16\" height=\"16\" viewBox=\"0 0 16 16\"><path d=\"%s\" fill=\"none\" stroke=\"{c}\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/></svg>" % path


static func _option_button(t: Theme) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		var source: StyleBox = t.get_stylebox(state, &"Button")
		var sb := source.duplicate() as StyleBox
		if sb is StyleBoxFlat:
			(sb as StyleBoxFlat).content_margin_right = 36.0
		t.set_stylebox(state, &"OptionButton", sb)
	t.set_icon(&"arrow", &"OptionButton", Styles.svg_texture(
		_chevron_svg(false).replace("{c}", Styles.svg_hex(Look.TEXT_MUTED))))
	t.set_constant(&"arrow_margin", &"OptionButton", 12)
	t.set_constant(&"icon_max_width", &"OptionButton", 0)
	t.set_color(&"font_color", &"OptionButton", Look.TEXT)
	t.set_color(&"font_hover_color", &"OptionButton", Look.TEXT)
	t.set_color(&"font_pressed_color", &"OptionButton", Look.TEXT)
	t.set_color(&"font_disabled_color", &"OptionButton", Look.TEXT_FAINT)


static func _popup_menu(t: Theme) -> void:
	var panel := Styles.with_shadow(Styles.box(Look.SURFACE_HI, Look.RADIUS_M, 1, Look.LINE, 6.0, 6.0), 16, 0.5)
	t.set_stylebox(&"panel", &"PopupMenu", panel)
	t.set_stylebox(&"hover", &"PopupMenu", Styles.box(Color(Look.MUSTARD, 0.16), Look.RADIUS_S, 0, Color.TRANSPARENT, 8.0, 4.0))
	t.set_stylebox(&"separator", &"PopupMenu", Styles.box(Look.LINE, 0, 0, Color.TRANSPARENT, 0.0, 0.5))
	t.set_font_size(&"font_size", &"PopupMenu", Look.FS_M)
	t.set_color(&"font_color", &"PopupMenu", Look.TEXT)
	t.set_color(&"font_hover_color", &"PopupMenu", Look.MUSTARD)
	t.set_color(&"font_disabled_color", &"PopupMenu", Look.TEXT_FAINT)
	t.set_color(&"font_accelerator_color", &"PopupMenu", Look.TEXT_FAINT)
	t.set_constant(&"v_separation", &"PopupMenu", 8)
	t.set_constant(&"item_start_padding", &"PopupMenu", 10)
	t.set_constant(&"item_end_padding", &"PopupMenu", 10)
	t.set_icon(&"checked", &"PopupMenu", _check_icon(true, false))
	t.set_icon(&"unchecked", &"PopupMenu", _check_icon(false, false))
	t.set_icon(&"radio_checked", &"PopupMenu", _radio_icon(true, false))
	t.set_icon(&"radio_unchecked", &"PopupMenu", _radio_icon(false, false))


static func _check_box(t: Theme) -> void:
	_toggle_base(t, &"CheckBox")
	t.set_icon(&"checked", &"CheckBox", _check_icon(true, false))
	t.set_icon(&"unchecked", &"CheckBox", _check_icon(false, false))
	t.set_icon(&"checked_disabled", &"CheckBox", _check_icon(true, true))
	t.set_icon(&"unchecked_disabled", &"CheckBox", _check_icon(false, true))
	t.set_icon(&"radio_checked", &"CheckBox", _radio_icon(true, false))
	t.set_icon(&"radio_unchecked", &"CheckBox", _radio_icon(false, false))
	t.set_icon(&"radio_checked_disabled", &"CheckBox", _radio_icon(true, true))
	t.set_icon(&"radio_unchecked_disabled", &"CheckBox", _radio_icon(false, true))


static func _check_button(t: Theme) -> void:
	_toggle_base(t, &"CheckButton")
	t.set_icon(&"checked", &"CheckButton", _switch_icon(true, false))
	t.set_icon(&"unchecked", &"CheckButton", _switch_icon(false, false))
	t.set_icon(&"checked_disabled", &"CheckButton", _switch_icon(true, true))
	t.set_icon(&"unchecked_disabled", &"CheckButton", _switch_icon(false, true))


static func _toggle_base(t: Theme, type: StringName) -> void:
	var clear := Styles.box(Color(1, 1, 1, 0), Look.RADIUS_S, 0, Color.TRANSPARENT, 6.0, 6.0)
	var hover := Styles.box(Color(1, 1, 1, 0.05), Look.RADIUS_S, 0, Color.TRANSPARENT, 6.0, 6.0)
	for state: StringName in [&"normal", &"pressed", &"disabled"]:
		t.set_stylebox(state, type, clear)
	t.set_stylebox(&"hover", type, hover)
	t.set_stylebox(&"hover_pressed", type, hover)
	t.set_stylebox(&"focus", type, Styles.focus_ring(Look.TEXT, Look.RADIUS_S + 2))
	t.set_font_size(&"font_size", type, Look.FS_M)
	t.set_color(&"font_color", type, Look.TEXT)
	t.set_color(&"font_hover_color", type, Look.TEXT)
	t.set_color(&"font_pressed_color", type, Look.TEXT)
	t.set_color(&"font_hover_pressed_color", type, Look.TEXT)
	t.set_color(&"font_focus_color", type, Look.TEXT)
	t.set_color(&"font_disabled_color", type, Look.TEXT_FAINT)
	t.set_constant(&"h_separation", type, 10)
	# Button's icon_max_width would otherwise shrink the toggle graphics.
	t.set_constant(&"icon_max_width", type, 0)


static func _check_icon(checked: bool, disabled: bool) -> Texture2D:
	var accent := Look.TEXT_FAINT if disabled else Look.MUSTARD
	var body: String
	if checked:
		body = "<rect x=\"1\" y=\"1\" width=\"20\" height=\"20\" rx=\"5\" fill=\"%s\"/><path d=\"M6 11.5L9.5 15L16 7.5\" fill=\"none\" stroke=\"%s\" stroke-width=\"2.6\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/>" % [Styles.svg_hex(accent), Styles.svg_hex(Look.TEXT_ON_LIGHT)]
	else:
		var edge := Look.LINE if disabled else Look.TEXT_FAINT
		body = "<rect x=\"2\" y=\"2\" width=\"18\" height=\"18\" rx=\"4.5\" fill=\"%s\" stroke=\"%s\" stroke-width=\"2\"/>" % [Styles.svg_hex(Look.SURFACE_LO), Styles.svg_hex(edge)]
	return Styles.svg_texture("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"22\" height=\"22\" viewBox=\"0 0 22 22\">%s</svg>" % body)


static func _radio_icon(checked: bool, disabled: bool) -> Texture2D:
	var accent := Look.TEXT_FAINT if disabled else Look.MUSTARD
	var ring := accent if checked else (Look.LINE if disabled else Look.TEXT_FAINT)
	var dot := "<circle cx=\"11\" cy=\"11\" r=\"5\" fill=\"%s\"/>" % Styles.svg_hex(accent) if checked else ""
	var body := "<circle cx=\"11\" cy=\"11\" r=\"9\" fill=\"%s\" stroke=\"%s\" stroke-width=\"2\"/>%s" % [Styles.svg_hex(Look.SURFACE_LO), Styles.svg_hex(ring), dot]
	return Styles.svg_texture("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"22\" height=\"22\" viewBox=\"0 0 22 22\">%s</svg>" % body)


static func _switch_icon(on: bool, disabled: bool) -> Texture2D:
	var track := Look.MUSTARD if on else Look.SURFACE_TOP
	if disabled:
		track = Look.SURFACE_HI
	var knob := Look.TEXT_ON_LIGHT if on else Look.TEXT_MUTED
	if disabled:
		knob = Look.TEXT_FAINT
	var cx := 29 if on else 13
	var body := "<rect x=\"1\" y=\"1\" width=\"40\" height=\"22\" rx=\"11\" fill=\"%s\"/><circle cx=\"%d\" cy=\"12\" r=\"8\" fill=\"%s\"/>" % [Styles.svg_hex(track), cx, Styles.svg_hex(knob)]
	return Styles.svg_texture("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"42\" height=\"24\" viewBox=\"0 0 42 24\">%s</svg>" % body)


static func _sliders(t: Theme) -> void:
	for type: StringName in [&"HSlider", &"VSlider"]:
		var track := Styles.box(Look.SURFACE_LO, 4, 1, Color(0, 0, 0, 0.5), 0.0, 3.0)
		var fill := Styles.box(Look.MUSTARD, 4, 0, Color.TRANSPARENT, 0.0, 3.0)
		if type == &"VSlider":
			track.content_margin_left = 3.0
			track.content_margin_right = 3.0
			fill.content_margin_left = 3.0
			fill.content_margin_right = 3.0
		t.set_stylebox(&"slider", type, track)
		t.set_stylebox(&"grabber_area", type, fill)
		t.set_stylebox(&"grabber_area_highlight", type, fill)
		t.set_icon(&"grabber", type, _knob(Look.TEXT))
		t.set_icon(&"grabber_highlight", type, _knob(Look.MUSTARD.lightened(0.25)))
		t.set_icon(&"grabber_disabled", type, _knob(Look.TEXT_FAINT))
		t.set_icon(&"tick", type, Styles.blank())


static func _knob(color: Color) -> Texture2D:
	var body := "<circle cx=\"11\" cy=\"12\" r=\"8\" fill=\"#000\" fill-opacity=\".35\"/><circle cx=\"11\" cy=\"11\" r=\"8\" fill=\"%s\"/>" % Styles.svg_hex(color)
	return Styles.svg_texture("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"22\" height=\"22\" viewBox=\"0 0 22 22\">%s</svg>" % body)


static func _scroll_bars(t: Theme) -> void:
	for type: StringName in [&"VScrollBar", &"HScrollBar"]:
		var vertical := type == &"VScrollBar"
		var scroll := Styles.box(Color(0, 0, 0, 0.18), 6, 0, Color.TRANSPARENT, 4.0 if vertical else 0.0, 0.0 if vertical else 4.0)
		t.set_stylebox(&"scroll", type, scroll)
		t.set_stylebox(&"scroll_focus", type, scroll)
		var grab := Styles.box(Color(Look.TEXT, 0.28), 6, 0, Color.TRANSPARENT, 4.0, 4.0)
		var grab_hi := Styles.box(Color(Look.TEXT, 0.45), 6, 0, Color.TRANSPARENT, 4.0, 4.0)
		t.set_stylebox(&"grabber", type, grab)
		t.set_stylebox(&"grabber_highlight", type, grab_hi)
		t.set_stylebox(&"grabber_pressed", type, Styles.box(Look.MUSTARD, 6, 0, Color.TRANSPARENT, 4.0, 4.0))
		for icon: StringName in [&"increment", &"increment_highlight", &"increment_pressed",
				&"decrement", &"decrement_highlight", &"decrement_pressed"]:
			t.set_icon(icon, type, Styles.blank())
	t.set_stylebox(&"panel", &"ScrollContainer", StyleBoxEmpty.new())


static func _item_list(t: Theme) -> void:
	t.set_stylebox(&"panel", &"ItemList", Styles.inset(Look.SURFACE_LO, Look.RADIUS_M, 6.0, 6.0))
	t.set_stylebox(&"focus", &"ItemList", StyleBoxEmpty.new())
	var selected := Styles.box(Color(Look.MUSTARD, 0.2), Look.RADIUS_S, 0, Color.TRANSPARENT, 6.0, 4.0)
	selected.border_width_left = 3
	selected.border_color = Look.MUSTARD
	t.set_stylebox(&"selected", &"ItemList", selected)
	t.set_stylebox(&"selected_focus", &"ItemList", selected)
	t.set_stylebox(&"hovered", &"ItemList", Styles.box(Color(1, 1, 1, 0.05), Look.RADIUS_S))
	t.set_stylebox(&"cursor", &"ItemList", StyleBoxEmpty.new())
	t.set_stylebox(&"cursor_unfocused", &"ItemList", StyleBoxEmpty.new())
	t.set_color(&"font_color", &"ItemList", Look.TEXT)
	t.set_color(&"font_hovered_color", &"ItemList", Look.TEXT)
	t.set_color(&"font_selected_color", &"ItemList", Look.TEXT)
	t.set_constant(&"v_separation", &"ItemList", 6)
	t.set_constant(&"h_separation", &"ItemList", 8)


static func _progress_bar(t: Theme) -> void:
	t.set_stylebox(&"background", &"ProgressBar", Styles.box(Look.SURFACE_LO, 99, 1, Color(0, 0, 0, 0.4), 0.0, 3.0))
	t.set_stylebox(&"fill", &"ProgressBar", Styles.box(Look.MUSTARD, 99, 0, Color.TRANSPARENT, 0.0, 3.0))
	t.set_font_size(&"font_size", &"ProgressBar", Look.FS_XS)
	t.set_color(&"font_color", &"ProgressBar", Look.TEXT)


static func _tabs(t: Theme) -> void:
	var tab := Styles.box(Color(1, 1, 1, 0), Look.RADIUS_S, 0, Color.TRANSPARENT, 14.0, 8.0)
	var selected := Styles.box(Color(1, 1, 1, 0), Look.RADIUS_S, 0, Color.TRANSPARENT, 14.0, 8.0)
	selected.border_width_bottom = 3
	selected.border_color = Look.MUSTARD
	var hover := Styles.box(Color(1, 1, 1, 0.05), Look.RADIUS_S, 0, Color.TRANSPARENT, 14.0, 8.0)
	for type: StringName in [&"TabBar", &"TabContainer"]:
		t.set_stylebox(&"tab_unselected", type, tab)
		t.set_stylebox(&"tab_hovered", type, hover)
		t.set_stylebox(&"tab_selected", type, selected)
		t.set_stylebox(&"tab_disabled", type, tab)
		t.set_stylebox(&"tab_focus", type, Styles.focus_ring(Look.TEXT, Look.RADIUS_S))
		t.set_color(&"font_unselected_color", type, Look.TEXT_MUTED)
		t.set_color(&"font_hovered_color", type, Look.TEXT)
		t.set_color(&"font_selected_color", type, Look.TEXT)
		t.set_color(&"font_disabled_color", type, Look.TEXT_FAINT)
		t.set_font_size(&"font_size", type, Look.FS_M)
	t.set_stylebox(&"panel", &"TabContainer", Styles.surface())
	t.set_stylebox(&"tabbar_background", &"TabContainer", StyleBoxEmpty.new())


static func _separators(t: Theme) -> void:
	var h := StyleBoxLine.new()
	h.color = Look.LINE_SOFT
	h.thickness = 1
	t.set_stylebox(&"separator", &"HSeparator", h)
	t.set_constant(&"separation", &"HSeparator", 12)
	var v := StyleBoxLine.new()
	v.color = Look.LINE_SOFT
	v.thickness = 1
	v.vertical = true
	t.set_stylebox(&"separator", &"VSeparator", v)
	t.set_constant(&"separation", &"VSeparator", 12)


static func _rich_text(t: Theme) -> void:
	t.set_font(&"normal_font", &"RichTextLabel", Look.FONT_BODY_REGULAR)
	t.set_font(&"bold_font", &"RichTextLabel", Look.FONT_BODY)
	t.set_font(&"italics_font", &"RichTextLabel", Look.FONT_BODY_REGULAR)
	t.set_font(&"mono_font", &"RichTextLabel", Look.FONT_BODY)
	for key: StringName in [&"normal_font_size", &"bold_font_size", &"italics_font_size",
			&"bold_italics_font_size", &"mono_font_size"]:
		t.set_font_size(key, &"RichTextLabel", Look.FS_M)
	t.set_color(&"default_color", &"RichTextLabel", Look.TEXT)
	t.set_color(&"selection_color", &"RichTextLabel", Color(Look.MUSTARD, 0.35))
	t.set_stylebox(&"normal", &"RichTextLabel", StyleBoxEmpty.new())
	t.set_stylebox(&"focus", &"RichTextLabel", StyleBoxEmpty.new())
	t.set_constant(&"line_separation", &"RichTextLabel", 3)


static func _tooltip(t: Theme) -> void:
	t.set_font(&"font", &"TooltipLabel", Look.FONT_BODY)
	t.set_font_size(&"font_size", &"TooltipLabel", Look.FS_S)
	t.set_color(&"font_color", &"TooltipLabel", Look.TEXT)
	t.set_color(&"font_shadow_color", &"TooltipLabel", Color(0, 0, 0, 0))


static func _windows(t: Theme) -> void:
	var chrome := Styles.with_shadow(Styles.box(Look.SURFACE, Look.RADIUS_L, 1, Look.LINE, 16.0, 16.0), 30, 0.6, Vector2(0, 12))
	chrome.expand_margin_top = 40.0
	chrome.set_border_width_all(1)
	t.set_stylebox(&"embedded_border", &"Window", chrome)
	t.set_stylebox(&"embedded_unfocused_border", &"Window", chrome)
	t.set_font(&"title_font", &"Window", Look.FONT_DISPLAY)
	t.set_font_size(&"title_font_size", &"Window", Look.FS_M)
	t.set_color(&"title_color", &"Window", Look.TEXT)
	t.set_constant(&"title_height", &"Window", 40)
	var body := Styles.box(Look.SURFACE, Look.RADIUS_L, 0, Color.TRANSPARENT, 20.0, 16.0)
	t.set_stylebox(&"panel", &"AcceptDialog", body)
	t.set_stylebox(&"panel", &"PopupPanel", Styles.with_shadow(
		Styles.box(Look.SURFACE_HI, Look.RADIUS_M, 1, Look.LINE, 10.0, 10.0), 16, 0.5))
