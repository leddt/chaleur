extends HBoxContainer
## Footer of the race preparation screens (local setup and online lobby,
## DESIGN §17), flat at the bottom of the drivers panel: the status line
## (first problem, or "ready") on the left, a secondary action (« Options
## avancées » / « Quitter le salon »), the primary button on the right
## (« Prendre le départ » / « Lancer la course » / « Prêt pour le départ »).

const Ui := preload("res://ui/screens/common/ui_bits.gd")

var primary: KitButton
var secondary: KitButton
## Local setup only (add_seed): the seed field behind « Options avancées ».
var seed_edit: LineEdit
var _status: Label
var _status_icon: TextureRect


func build(primary_button: KitButton, secondary_button: KitButton) -> void:
	add_theme_constant_override(&"separation", 12)
	_status_icon = Ui.icon(&"info", 22, Look.TEXT_MUTED)
	add_child(_status_icon)
	_status = Ui.label("", &"", Look.FS_M)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_status)
	secondary = secondary_button
	secondary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(secondary)
	primary = primary_button
	primary.custom_minimum_size = Vector2(240, 50)
	add_child(primary)


## The seed (an expert option) folded behind the secondary toggle button;
## [param on_seed] receives the typed text.
func add_seed(seed_text: String, on_seed: Callable) -> void:
	var seed_label := Ui.label(Txt.UI.SETUP_SEED_SHORT, &"", Look.FS_M)
	seed_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seed_edit = LineEdit.new()
	seed_edit.placeholder_text = Txt.UI.SETUP_SEED_RANDOM
	seed_edit.custom_minimum_size = Vector2(130, 0)
	seed_edit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seed_edit.tooltip_text = Txt.UI.SETUP_SEED_HINT
	seed_edit.text = seed_text
	seed_edit.text_changed.connect(on_seed)
	var at := secondary.get_index() + 1
	add_child(seed_label)
	move_child(seed_label, at)
	add_child(seed_edit)
	move_child(seed_edit, at + 1)
	secondary.toggle_mode = true
	secondary.toggled.connect(func(on: bool) -> void:
		seed_label.visible = on
		seed_edit.visible = on)
	secondary.button_pressed = seed_text.strip_edges() != ""
	seed_label.visible = secondary.button_pressed
	seed_edit.visible = secondary.button_pressed


func set_status(text: String, icon_name: StringName, color: Color) -> void:
	_status.text = text
	_status.add_theme_color_override(&"font_color", color if color != Look.SUCCESS else Look.TEXT)
	_status_icon.texture = Icons.tex(icon_name, 22, color)


func status_text() -> String:
	return _status.text
