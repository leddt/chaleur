extends CenterContainer
## "Connexion à la partie" / "Ouverture du salon": a card with the live
## connection status (Txt.Net.status), animated dots and "Annuler".

signal cancel_pressed

const Ui := preload("res://ui/screens/common/ui_bits.gd")

var title_label: Label
var status_label: Label
var cancel_button: KitButton
var _dots: Label
var _t := 0.0


func _init() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var card := Ui.panel(&"Raised", 32)
	card.custom_minimum_size = Vector2(560, 0)
	add_child(card)
	var col := Ui.vbox(16)
	card.add_child(col)
	var top := Ui.hbox(18)
	top.add_child(Ui.icon(&"network", 56, Look.INFO))
	var titles := Ui.vbox(4)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := Ui.hbox(0)
	title_label = Ui.label("", &"Title", Look.FS_XL)
	row.add_child(title_label)
	_dots = Ui.label("", &"Title", Look.FS_XL, Look.MUSTARD)
	_dots.custom_minimum_size = Vector2(40, 0)
	row.add_child(_dots)
	titles.add_child(row)
	status_label = Ui.label("", &"Subheading", Look.FS_M, Look.TEXT_MUTED)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titles.add_child(status_label)
	top.add_child(titles)
	col.add_child(top)
	var kerb := KitKerb.new()
	kerb.custom_minimum_size = Vector2(0, 6)
	kerb.color_a = Look.INFO
	kerb.scroll_speed = 40.0
	col.add_child(kerb)
	var actions := Ui.hbox(10)
	actions.alignment = BoxContainer.ALIGNMENT_END
	cancel_button = KitButton.make(Txt.Net.CANCEL, KitButton.Variant.SECONDARY, &"cross")
	cancel_button.pressed.connect(func() -> void: cancel_pressed.emit())
	actions.add_child(cancel_button)
	col.add_child(actions)
	visible = false


func show_state(title: String, status_text: String) -> void:
	title_label.text = title
	status_label.text = status_text
	status_label.visible = status_text != ""


func title_text() -> String:
	return title_label.text


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_dots.text = ".".repeat(1 + int(_t * 2.5) % 3)
