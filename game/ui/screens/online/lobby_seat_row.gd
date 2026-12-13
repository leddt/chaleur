extends PanelContainer
## One seat of the online lobby: colour chip, name (with "toi" / "hôte"),
## kind (humain local / humain à distance / ordinateur + niveau), ready state
## and, for the host, Retirer / Exclure and the computer level button.

signal level_pressed(index: int)
signal remove_pressed(index: int)
signal kick_pressed(index: int)

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const Logic := preload("res://ui/screens/online/lobby_logic.gd")

var index := 0
var name_label: Label
var kind_button: KitButton
var state_label: Label
var action_button: KitButton
var _chip: PanelContainer
var _state_icon: TextureRect


func _init() -> void:
	var row := Ui.hbox(12)
	add_child(row)
	_chip = PanelContainer.new()
	_chip.custom_minimum_size = Vector2(40, 40)
	row.add_child(_chip)
	var col := Ui.vbox(0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	name_label = Ui.label("", &"", Look.FS_L)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.clip_text = true
	col.add_child(name_label)
	kind_button = KitButton.make("", KitButton.Variant.GHOST)
	kind_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	kind_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	kind_button.add_theme_font_size_override(&"font_size", Look.FS_S)
	kind_button.pressed.connect(func() -> void: level_pressed.emit(index))
	col.add_child(kind_button)
	_state_icon = Ui.icon(&"check", 20, Look.SUCCESS)
	row.add_child(_state_icon)
	state_label = Ui.label("", &"", Look.FS_M)
	state_label.custom_minimum_size = Vector2(120, 0)
	state_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(state_label)
	action_button = KitButton.make("", KitButton.Variant.GHOST, &"cross")
	action_button.custom_minimum_size = Vector2(118, 0)
	action_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	action_button.pressed.connect(_on_action)
	row.add_child(action_button)


## Shows seat [param i] of a lobby view. [param me]: this device's seat;
## [param host]: the host edits (level, remove, kick).
func show_seat(i: int, seat: Dictionary, me: int, host: bool) -> void:
	index = i
	var kind := str(seat.get("kind", ""))
	var open := bool(seat.get("open", false))
	var color := Palette.player_color(int(seat.get("color_index", 0)))
	_chip.add_theme_stylebox_override(&"panel", _chip_style(color, open))
	for c in _chip.get_children():
		c.queue_free()
	var car := Ui.icon(&"car" if not open else &"network", 24, Palette.text_on(color) if not open else Look.TEXT_FAINT)
	car.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_chip.add_child(car)
	var who := str(seat.get("name", ""))
	if open:
		who = Txt.Net.OPEN_SEAT
	elif i == me:
		who = "%s (%s)" % [who, Txt.Net.YOU]
	elif kind == "human":
		who = "%s (%s)" % [who, Txt.Net.HOST_MARK]
	name_label.text = who
	name_label.add_theme_color_override(&"font_color", Look.TEXT_MUTED if open else Look.TEXT)
	kind_button.text = Txt.Net.OPEN_SEAT_HINT if open else Logic.kind_label(seat, host)
	kind_button.icon_name = {"human": &"human" if host else &"network", "remote": &"network"}.get(kind, &"bot")
	var editable_level := host and kind == "bot"
	kind_button.mouse_filter = Control.MOUSE_FILTER_STOP if editable_level else Control.MOUSE_FILTER_IGNORE
	kind_button.focus_mode = Control.FOCUS_ALL if editable_level else Control.FOCUS_NONE
	kind_button.tooltip_text = Txt.Net.LEVEL_TIP if editable_level else ""
	_show_state(kind, open, bool(seat.get("ready", false)), bool(seat.get("connected", true)))
	var can_kick := host and kind == "remote" and not open
	var can_remove := host and i > 0 and not can_kick
	var shown := can_kick or can_remove
	action_button.modulate.a = 1.0 if shown else 0.0
	action_button.mouse_filter = Control.MOUSE_FILTER_STOP if shown else Control.MOUSE_FILTER_IGNORE
	action_button.focus_mode = Control.FOCUS_ALL if shown else Control.FOCUS_NONE
	action_button.visible = host
	action_button.text = Txt.Net.KICK if can_kick else Txt.Net.REMOVE_SEAT
	action_button.set_meta(&"kick", can_kick)
	add_theme_stylebox_override(&"panel", _row_style(i == me))


func _show_state(kind: String, open: bool, is_ready: bool, connected: bool) -> void:
	var text := ""
	var icon_name: StringName = &""
	var color := Look.TEXT_MUTED
	if kind == "remote" and not open:
		if not connected:
			text = Txt.Net.OFFLINE
			icon_name = &"warning"
			color = Look.WARNING
		elif is_ready:
			text = Txt.Net.READY
			icon_name = &"check"
			color = Look.SUCCESS
		else:
			text = Txt.Net.NOT_READY
			icon_name = &"pause"
	elif not open:
		text = Txt.Net.READY
		icon_name = &"check"
		color = Look.SUCCESS
	state_label.text = text
	state_label.add_theme_color_override(&"font_color", color)
	_state_icon.texture = Icons.tex(icon_name, 20, color) if icon_name != &"" else null


func _on_action() -> void:
	if bool(action_button.get_meta(&"kick", false)):
		kick_pressed.emit(index)
	else:
		remove_pressed.emit(index)


static func _chip_style(color: Color, open: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color if not open else Color(Look.SURFACE_HI, 0.6)
	sb.set_corner_radius_all(Look.RADIUS_S + 2)
	sb.border_width_bottom = 3
	sb.border_color = color.darkened(0.4) if not open else Look.TEXT_FAINT
	if open:
		sb.set_border_width_all(2)
		sb.border_color = Color(Look.TEXT_FAINT, 0.6)
	return sb


static func _row_style(mine: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Look.SURFACE_HI if mine else Color(Look.SURFACE, 0.9)
	sb.set_corner_radius_all(Look.RADIUS_M)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	sb.border_width_left = 4 if mine else 0
	sb.border_color = Look.MUSTARD
	return sb
