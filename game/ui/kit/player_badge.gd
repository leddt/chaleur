class_name PlayerBadge
extends PanelContainer
## Standings row: colour car chip (with race position), name, gear, engine Heat,
## lap and a status icon (planned ✓, playing ▶, finished 🏁, bot, remote).
##
## [codeblock]
## var row := PlayerBadge.new()
## row.set_player("Léa", Look.player_color(0), 1)
## row.set_stats(3, 4, 2, 3)          # gear, engine heat, lap, laps
## row.set_status(&"planned")         # waiting | planned | active | finished
## row.active = true
## [/codeblock]

const STATUS_ICONS := {
	&"waiting": &"", &"planned": &"check", &"active": &"play", &"finished": &"flag",
}

## Highlights the row (acting player).
var active: bool = false:
	set(value):
		active = value
		_restyle()

var _color: Color = Look.player_color(0)
var _chip: PanelContainer
var _chip_icon: TextureRect
var _position: Label
var _name: Label
var _gear: Label
var _heat: Label
var _lap: Label
var _status: TextureRect
var _kind: TextureRect


func _init() -> void:
	custom_minimum_size = Vector2(220, 0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	add_child(row)
	_chip = PanelContainer.new()
	_chip.custom_minimum_size = Vector2(44, 44)
	row.add_child(_chip)
	var chip_stack := VBoxContainer.new()
	chip_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	chip_stack.add_theme_constant_override(&"separation", -6)
	_chip.add_child(chip_stack)
	_chip_icon = TextureRect.new()
	_chip_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	chip_stack.add_child(_chip_icon)
	_position = Label.new()
	_position.theme_type_variation = &"Heading"
	_position.add_theme_font_size_override(&"font_size", Look.FS_XS)
	_position.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip_stack.add_child(_position)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override(&"separation", 0)
	row.add_child(col)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override(&"separation", 4)
	col.add_child(name_row)
	_name = Label.new()
	_name.add_theme_font_size_override(&"font_size", Look.FS_L)
	_name.clip_text = true
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(_name)
	_kind = TextureRect.new()
	_kind.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	name_row.add_child(_kind)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override(&"separation", 10)
	col.add_child(stats)
	_gear = _stat(stats, &"gear", Look.TEXT_MUTED)
	_heat = _stat(stats, &"heat", Look.HEAT)
	_lap = _stat(stats, &"flag", Look.TEXT_MUTED)
	_status = TextureRect.new()
	_status.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_status.custom_minimum_size = Vector2(24, 24)
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_status)
	_restyle()


## Name, seat colour and race position (0 hides the position).
func set_player(player_name: String, color: Color, race_position: int = 0) -> void:
	_name.text = player_name
	_color = color
	_position.text = Txt.ordinal(race_position) if race_position > 0 else ""
	_position.visible = race_position > 0
	_restyle()


## Gear, engine Heat count, current lap / total laps.
func set_stats(gear: int, engine_heat: int, lap: int, laps: int) -> void:
	_gear.text = "R%d" % gear
	_heat.text = str(engine_heat)
	_lap.text = "%d/%d" % [lap, laps]
	tooltip_text = "%s\nRapport %d · %d Chaleur au moteur · Tour %d sur %d" % [_name.text, gear, engine_heat, lap, laps]


## Status icon: &"waiting", &"planned", &"active" or &"finished".
func set_status(status: StringName) -> void:
	var icon: StringName = STATUS_ICONS.get(status, &"")
	var color := Look.SUCCESS if status == &"planned" else (Look.MUSTARD if status == &"finished" else _color)
	_status.texture = Icons.tex(icon, 20, color) if icon != &"" else null


## Seat kind icon: &"human" (none shown), &"bot" or &"network".
func set_kind(kind: StringName) -> void:
	_kind.texture = Icons.tex(kind, 16, Look.TEXT_FAINT) if kind != &"human" else null


func _stat(parent: Control, icon_id: StringName, color: Color) -> Label:
	var box := HBoxContainer.new()
	box.add_theme_constant_override(&"separation", 3)
	var icon := TextureRect.new()
	icon.texture = Icons.tex(icon_id, 15, color)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	box.add_child(icon)
	var label := Label.new()
	label.theme_type_variation = &"Muted"
	label.add_theme_font_size_override(&"font_size", Look.FS_S)
	box.add_child(label)
	parent.add_child(box)
	return label


func _restyle() -> void:
	var chip := StyleBoxFlat.new()
	chip.bg_color = _color
	chip.set_corner_radius_all(Look.RADIUS_S + 2)
	chip.border_width_bottom = 3
	chip.border_color = _color.darkened(0.4)
	chip.anti_aliasing = true
	_chip.add_theme_stylebox_override(&"panel", chip)
	var ink := Look.text_on(_color)
	_chip_icon.texture = Icons.tex(&"car", 24, ink)
	_position.add_theme_color_override(&"font_color", ink)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Look.SURFACE_HI if active else Color(Look.SURFACE, 0.9)
	panel.set_corner_radius_all(Look.RADIUS_M)
	panel.content_margin_left = 8
	panel.content_margin_right = 10
	panel.content_margin_top = 6
	panel.content_margin_bottom = 6
	panel.border_width_left = 4 if active else 0
	panel.border_color = _color
	if active:
		panel.shadow_color = Color(_color, 0.25)
		panel.shadow_size = 10
	panel.anti_aliasing = true
	add_theme_stylebox_override(&"panel", panel)
	_name.add_theme_color_override(&"font_color", Look.TEXT if active else Color(Look.TEXT, 0.9))


func _make_custom_tooltip(for_text: String) -> Object:
	return KitTooltip.build(for_text)
