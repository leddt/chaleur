extends VBoxContainer
## First view of the online lobby: the player's name and colour, then two
## cards side by side, "Héberger une partie" (by code through the relay, or
## direct IP + port) and "Rejoindre une partie" (code or address), and an
## error banner for the last failure.

signal host_requested(relay: bool, server: String, port: int)
signal join_requested(text: String)

const Ui := preload("res://ui/screens/common/ui_bits.gd")

var name_edit: LineEdit
var color_index := 0
var relay := true
var server_edit: LineEdit
var port_edit: SpinBox
var join_edit: LineEdit
var host_button: KitButton
var join_button: KitButton
var error_panel: PanelContainer
var error_label: Label
var error_title: Label
var _swatches: Array[Button] = []
var _mode_row: HBoxContainer
var _relay_box: Control
var _direct_box: Control
var _mode_hint: Label


func _init() -> void:
	add_theme_constant_override(&"separation", 16)
	add_child(_identity())
	error_panel = Ui.panel(&"", 14)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Look.DANGER, 0.18)
	sb.border_color = Look.DANGER
	sb.border_width_left = 4
	sb.set_corner_radius_all(Look.RADIUS_M)
	sb.set_content_margin_all(12)
	error_panel.add_theme_stylebox_override(&"panel", sb)
	var erow := Ui.hbox(12)
	erow.add_child(Ui.icon(&"warning", 26, Look.DANGER))
	var etext := Ui.vbox(0)
	error_title = Ui.label(Txt.Net.ERROR_TITLE, &"Heading", Look.FS_M, Look.DANGER)
	etext.add_child(error_title)
	error_label = Ui.label("", &"", Look.FS_M)
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	error_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	etext.add_child(error_label)
	etext.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	erow.add_child(etext)
	error_panel.add_child(erow)
	error_panel.visible = false
	add_child(error_panel)
	var cards := Ui.hbox(20)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(cards)
	cards.add_child(_host_card())
	cards.add_child(_join_card())


## Prefills the name, colour and noray server.
func setup(p_name: String, color: int, server: String) -> void:
	name_edit.text = p_name
	server_edit.text = server
	_pick_color(color)


func player_name() -> String:
	return name_edit.text.strip_edges()


func show_error(text: String, title: String = Txt.Net.ERROR_TITLE) -> void:
	error_title.text = title
	error_label.text = text
	error_panel.visible = text != ""


func _identity() -> Control:
	var panel := Ui.panel(&"Raised", 14)
	var row := Ui.hbox(14)
	panel.add_child(row)
	row.add_child(Ui.icon(&"human", 24, Look.MUSTARD))
	var title := Ui.label(Txt.Net.IDENTITY_TITLE.to_upper(), &"Eyebrow")
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	name_edit = LineEdit.new()
	name_edit.placeholder_text = Txt.Net.NAME_PLACEHOLDER
	name_edit.max_length = 14
	name_edit.custom_minimum_size = Vector2(260, 0)
	row.add_child(name_edit)
	var swatches := Ui.hbox(6)
	swatches.tooltip_text = Txt.Net.COLOR_TIP
	for c in Palette.player_color_count():
		var b := Button.new()
		b.custom_minimum_size = Vector2(34, 34)
		b.focus_mode = Control.FOCUS_ALL
		b.tooltip_text = Txt.Net.COLOR_TIP
		b.pressed.connect(_pick_color.bind(c))
		swatches.add_child(b)
		_swatches.append(b)
	row.add_child(swatches)
	return panel


func _pick_color(c: int) -> void:
	color_index = clampi(c, 0, Palette.player_color_count() - 1)
	for i in _swatches.size():
		var sb := StyleBoxFlat.new()
		sb.bg_color = Palette.player_color(i)
		sb.set_corner_radius_all(17)
		sb.set_border_width_all(3 if i == color_index else 0)
		sb.border_color = Look.TEXT
		for state: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
			_swatches[i].add_theme_stylebox_override(state, sb)


func _card(title: String, icon_name: StringName, text: String) -> VBoxContainer:
	var panel := Ui.panel(&"", 22)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 1.0
	var col := Ui.vbox(12)
	panel.add_child(col)
	var head := Ui.hbox(12)
	head.add_child(Ui.icon(icon_name, 40, Look.MUSTARD))
	var titles := Ui.vbox(2)
	titles.add_child(Ui.label(title, &"Title", Look.FS_XL))
	var hint := Ui.hint(text, 380)
	titles.add_child(hint)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	col.add_child(head)
	var kerb := KitKerb.new()
	kerb.custom_minimum_size = Vector2(0, 5)
	col.add_child(kerb)
	col.set_meta(&"panel", panel)
	return col


func _host_card() -> Control:
	var col := _card(Txt.Net.HOST_TITLE, &"flag", Txt.Net.HOST_TEXT)
	_mode_row = Ui.segmented([Txt.Net.MODE_RELAY, Txt.Net.MODE_DIRECT], 0, _on_mode, [&"network", &"settings"])
	col.add_child(_mode_row)
	_mode_hint = Ui.hint(Txt.Net.RELAY_HINT, 380)
	col.add_child(_mode_hint)
	var relay_box := Ui.vbox(4)
	relay_box.add_child(Ui.label(Txt.Net.NORAY_LABEL, &"Muted", Look.FS_S))
	server_edit = LineEdit.new()
	server_edit.placeholder_text = Txt.Net.NORAY_PLACEHOLDER
	relay_box.add_child(server_edit)
	_relay_box = relay_box
	col.add_child(relay_box)
	var direct_box := Ui.hbox(10)
	var port_label := Ui.label(Txt.Net.PORT_LABEL, &"", Look.FS_M)
	port_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	direct_box.add_child(port_label)
	port_edit = SpinBox.new()
	port_edit.min_value = 1024
	port_edit.max_value = 65535
	port_edit.value = 7777
	port_edit.custom_minimum_size = Vector2(140, 0)
	direct_box.add_child(port_edit)
	direct_box.visible = false
	_direct_box = direct_box
	col.add_child(direct_box)
	col.add_child(Ui.spacer(false))
	host_button = KitButton.make(Txt.Net.HOST_BUTTON, KitButton.Variant.PRIMARY, &"flag")
	host_button.custom_minimum_size = Vector2(0, 50)
	host_button.pressed.connect(func() -> void:
		host_requested.emit(relay, server_edit.text.strip_edges(), int(port_edit.value)))
	col.add_child(host_button)
	return col.get_meta(&"panel")


func _join_card() -> Control:
	var col := _card(Txt.Net.JOIN_TITLE, &"network", Txt.Net.JOIN_TEXT)
	var row := Ui.hbox(8)
	join_edit = LineEdit.new()
	join_edit.placeholder_text = Txt.Net.JOIN_PLACEHOLDER
	join_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_edit.custom_minimum_size = Vector2(0, 46)
	join_edit.add_theme_font_size_override(&"font_size", Look.FS_L)
	join_edit.text_submitted.connect(func(t: String) -> void: join_requested.emit(t))
	row.add_child(join_edit)
	var paste := KitButton.make(Txt.Net.PASTE, KitButton.Variant.SECONDARY, &"deck")
	paste.pressed.connect(func() -> void:
		join_edit.text = DisplayServer.clipboard_get().strip_edges()
		join_edit.grab_focus())
	row.add_child(paste)
	col.add_child(row)
	for tip: Array in Txt.Net.JOIN_TIPS:
		var line := Ui.hbox(10)
		line.add_child(Ui.icon(StringName(tip[0]), 20, Look.MUSTARD))
		var text := Ui.hint(str(tip[1]), 470)
		text.add_theme_color_override(&"font_color", Look.TEXT)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(text)
		col.add_child(line)
	col.add_child(Ui.spacer(false))
	join_button = KitButton.make(Txt.Net.JOIN_BUTTON, KitButton.Variant.PRIMARY, &"play", "Entrée")
	join_button.custom_minimum_size = Vector2(0, 50)
	join_button.pressed.connect(func() -> void: join_requested.emit(join_edit.text))
	col.add_child(join_button)
	return col.get_meta(&"panel")


func _on_mode(i: int) -> void:
	relay = i == 0
	_relay_box.visible = relay
	_direct_box.visible = not relay
	_mode_hint.text = Txt.Net.RELAY_HINT if relay else Txt.Net.DIRECT_HINT
