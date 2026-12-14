extends PanelContainer
## « MODULE GARAGE » panel of the race preparation screens (local setup and
## online lobby, DESIGN §17): Sans Garage / Repêchage / Départ rapide, what
## the mode does, and the card sets of a draft (« Cartes de base »,
## « Cartes avancées »). Read-only for lobby clients.

## A new choice: mode "off" | "draft" | "quick" and the draft card sets.
signal changed(mode: String, regular: bool, advanced: bool)

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const MODES: Array[String] = ["off", "draft", "quick"]

var editable := true
var mode := "off"
var regular := true
var advanced := false
var hint: Label
var regular_box: CheckBox
var advanced_box: CheckBox
var _mode_row: HBoxContainer
var _pools: HBoxContainer


func build(p_editable: bool) -> void:
	editable = p_editable
	var sb := get_theme_stylebox(&"panel").duplicate() as StyleBox
	if sb != null:
		for side: Side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			sb.set_content_margin(side, 16)
		add_theme_stylebox_override(&"panel", sb)
	var col := Ui.vbox(10)
	add_child(col)
	col.add_child(Ui.section_title(Txt.UI.SETUP_GARAGE, &"settings"))
	_mode_row = Ui.segmented([Txt.UI.GARAGE_OFF, Txt.UI.GARAGE_DRAFT, Txt.UI.GARAGE_QUICK], 0, func(i: int) -> void:
		mode = MODES[i]
		_emit())
	col.add_child(_mode_row)
	hint = Ui.hint("", 340)
	hint.custom_minimum_size = Vector2(340, 44)
	col.add_child(hint)
	_pools = Ui.hbox(18)
	regular_box = _check(Txt.UI.GARAGE_REGULAR, func(on: bool) -> void: regular = on)
	advanced_box = _check(Txt.UI.GARAGE_ADVANCED, func(on: bool) -> void: advanced = on)
	_pools.add_child(regular_box)
	_pools.add_child(advanced_box)
	col.add_child(_pools)


func show_state(p_mode: String, p_regular: bool, p_advanced: bool) -> void:
	mode = p_mode if p_mode in MODES else "off"
	regular = p_regular
	advanced = p_advanced
	var i := MODES.find(mode)
	Ui.set_segment(_mode_row, i)
	Ui.set_segment_readonly(_mode_row, not editable)
	regular_box.set_pressed_no_signal(regular)
	advanced_box.set_pressed_no_signal(advanced)
	hint.text = [Txt.UI.SETUP_GARAGE_OFF_HINT, Txt.UI.GARAGE_DRAFT_HINT, Txt.UI.GARAGE_QUICK_HINT][i]
	_pools.visible = mode == "draft"


func _check(text: String, cb: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	if not editable:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(func(on: bool) -> void:
		cb.call(on)
		_emit())
	return c


func _emit() -> void:
	changed.emit(mode, regular, advanced)
