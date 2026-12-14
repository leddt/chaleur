extends RefCounted
## Column sizes and cell factories of the driver table (driver_row.gd,
## driver_table.gd): fixed-width slots, plain text cells, the colour swatch,
## the online state, and the flat row style (divider, « toi » tint).

const Ui := preload("res://ui/screens/common/ui_bits.gd")

const SEP := 8
const ROW_H := 40.0
## « toi » accent bar on the left of the row.
const BAR := 3.0
const COL_COLOR := 44.0
## Room for "À distance" plus the « HÔTE » tag (driver_row.gd).
const COL_KIND := 132.0
const COL_LEVEL := 114.0
## Wide enough for "−2 Chaleur" plus the dropdown arrow (compact padding).
const COL_HANDICAP := 126.0
const COL_STATE := 100.0
## The ghost cross button's own minimum width (driver_row.gd): a smaller slot
## would grow and push every cell left of the column heads.
const COL_ACTION := 50.0
## Table inputs are tighter than form inputs: [left, right] padding (an
## OptionButton adds its arrow and arrow margin on the right).
const PAD_OPTION := [10.0, 4.0]
const PAD_BUTTON := [10.0, 10.0]
## Fixed-width cell holding one visible child (input or its read-only text).
## Never takes a share of the spare width: only the name column expands, so
## the cells stay under driver_table.gd's column heads at any window size.
static func slot(width: float) -> HBoxContainer:
	var s := HBoxContainer.new()
	s.custom_minimum_size = Vector2(width, 0)
	s.size_flags_horizontal = Control.SIZE_FILL
	return s


static func text(font_size: int = Look.FS_M, color: Color = Look.TEXT_MUTED) -> Label:
	var l := Ui.label("", &"", font_size, color)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	# A long text is cut, it never widens its fixed slot.
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l


## Icon + text, read-only (type of a driver the player cannot change, state).
static func icon_text() -> HBoxContainer:
	var box := Ui.hbox(8)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(Ui.icon(&"human", 20, Look.TEXT_MUTED))
	box.add_child(text())
	return box


static func set_icon_text(box: HBoxContainer, icon_name: StringName, label: String, color: Color) -> void:
	var icon := box.get_child(0) as TextureRect
	icon.texture = Icons.tex(icon_name, 20, color) if icon_name != &"" else null
	var l := box.get_child(1) as Label
	l.text = label
	l.add_theme_color_override(&"font_color", color)


static func option(items: Array) -> OptionButton:
	var o := OptionButton.new()
	for t: Variant in items:
		o.add_item(str(t))
	o.fit_to_longest_item = false
	o.clip_text = true
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	compact(o, &"OptionButton", PAD_OPTION)
	return o


## Narrower paddings on [param c] (theme type [param type]): [param pad] =
## [left, right], and 5 px less above and below. A KitButton resets its
## overrides in _ready: call it afterwards for those.
static func compact(c: Control, type: StringName, pad: Array) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus", &"read_only"]:
		if not c.has_theme_stylebox(state, type) or (state == &"focus" and c is Button):
			continue
		var copy := c.get_theme_stylebox(state, type).duplicate() as StyleBox
		copy.content_margin_left = float(pad[0])
		copy.content_margin_right = float(pad[1])
		copy.content_margin_top = maxf(copy.content_margin_top - 5.0, 2.0)
		copy.content_margin_bottom = maxf(copy.content_margin_bottom - 5.0, 3.0)
		c.add_theme_stylebox_override(state, copy)


## [icon, label] of a driver type: human (on this device), bot, remote
## (another device), open (online place nobody holds yet).
static func kind_display(kind: String) -> Array:
	match kind:
		"bot":
			return [&"bot", Txt.UI.SEAT_BOT]
		"remote":
			return [&"network", Txt.UI.SEAT_REMOTE]
		"open":
			return [&"network", Txt.UI.SEAT_OPEN]
	return [&"human", Txt.UI.SEAT_HUMAN]


## Online state cell: "ready" | "not_ready" | "offline" | "waiting" | "" (none).
static func show_state(box: HBoxContainer, key: String) -> void:
	match key:
		"ready":
			set_icon_text(box, &"check", Txt.Net.READY, Look.SUCCESS)
		"not_ready":
			set_icon_text(box, &"pause", Txt.Net.NOT_READY, Look.TEXT_MUTED)
		"offline":
			set_icon_text(box, &"warning", Txt.Net.OFFLINE, Look.WARNING)
		"waiting":
			set_icon_text(box, &"network", Txt.Net.WAITING, Look.TEXT_FAINT)
		_:
			set_icon_text(box, &"", "", Look.TEXT_MUTED)


## The car-coloured swatch (click = next free colour when editable).
static func swatch() -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(COL_COLOR, 34)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return b


static func paint_swatch(b: Button, color_index: int, open: bool, editable: bool) -> void:
	var color := Palette.player_color(color_index)
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(Look.RADIUS_S)
		sb.bg_color = Color.TRANSPARENT if open else (color.lightened(0.12) if state == &"hover" else color)
		if open:
			sb.set_border_width_all(2)
			sb.border_color = Color(Look.TEXT_FAINT, 0.6)
		if state == &"focus":
			sb.draw_center = false
			sb.set_border_width_all(2)
			sb.border_color = Look.SELECTION
			sb.set_expand_margin_all(3)
		b.add_theme_stylebox_override(state, sb)
	b.icon = Icons.tex(&"network" if open else &"car", 20, Look.TEXT_FAINT if open else Palette.text_on(color))
	# Read-only swatches keep their full colour (the icon is pre-tinted).
	b.add_theme_color_override(&"icon_disabled_color", Color.WHITE)
	b.disabled = not editable or open
	b.focus_mode = Control.FOCUS_ALL if editable and not open else Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if editable and not open else Control.CURSOR_ARROW
	var tip := "" if open else Palette.player_color_name(color_index)
	b.tooltip_text = Txt.UI.setup_color_tip(tip) if editable and not open else tip


## Flat row: transparent, a 1 px divider below; « toi » gets a light tint.
static func row_style(me: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Look.MUSTARD, 0.07) if me else Color.TRANSPARENT
	sb.border_width_bottom = 1
	sb.border_color = Look.LINE_SOFT
	sb.content_margin_right = 4
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	return sb
