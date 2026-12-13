extends PanelContainer
## Footer bar of the local setup screen: « Options avancées » (seed), the
## status line (first problem or "ready") and « Lancer la course » (Entrée).

const Ui := preload("res://ui/screens/common/ui_bits.gd")

var seed_edit: LineEdit
var start_button: KitButton
var _status: Label
var _status_icon: TextureRect


## [param on_start] runs on « Lancer », [param on_seed] receives the typed seed.
func build(seed_text: String, on_start: Callable, on_seed: Callable) -> void:
	theme_type_variation = &"Raised"
	var sb := get_theme_stylebox(&"panel", &"Raised").duplicate() as StyleBox
	if sb != null:
		for side: Side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			sb.set_content_margin(side, 12)
		add_theme_stylebox_override(&"panel", sb)
	var row := Ui.hbox(12)
	add_child(row)
	# The seed is an expert option: folded behind « Options avancées ».
	var seed_label := Ui.label(Txt.UI.SETUP_SEED_SHORT, &"", Look.FS_M)
	seed_edit = LineEdit.new()
	seed_edit.placeholder_text = Txt.UI.SETUP_SEED_RANDOM
	seed_edit.custom_minimum_size = Vector2(130, 0)
	seed_edit.tooltip_text = Txt.UI.SETUP_SEED_HINT
	seed_edit.text = seed_text
	seed_edit.text_changed.connect(on_seed)
	var advanced := KitButton.make(Txt.UI.SETUP_ADVANCED, KitButton.Variant.GHOST, &"settings")
	advanced.tooltip_text = Txt.UI.SETUP_SEED_HINT
	advanced.toggle_mode = true
	advanced.toggled.connect(func(on: bool) -> void:
		seed_label.visible = on
		seed_edit.visible = on)
	row.add_child(advanced)
	row.add_child(seed_label)
	row.add_child(seed_edit)
	advanced.button_pressed = seed_text.strip_edges() != ""
	seed_label.visible = advanced.button_pressed
	seed_edit.visible = advanced.button_pressed
	_status_icon = Ui.icon(&"info", 22, Look.TEXT_MUTED)
	row.add_child(_status_icon)
	_status = Ui.label("", &"", Look.FS_M)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(_status)
	start_button = KitButton.make(Txt.UI.SETUP_START, KitButton.Variant.PRIMARY, &"flag", "Entrée")
	start_button.custom_minimum_size = Vector2(250, 50)
	start_button.pressed.connect(on_start)
	row.add_child(start_button)


func set_status(text: String, icon_name: StringName, color: Color) -> void:
	_status.text = text
	_status.add_theme_color_override(&"font_color", color if color != Look.SUCCESS else Look.TEXT)
	_status_icon.texture = Icons.tex(icon_name, 22, color)


func status_text() -> String:
	return _status.text
