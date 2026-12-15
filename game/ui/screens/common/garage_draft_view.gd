extends HBoxContainer
## Layout of the Garage draft: pick-order strip, market, action bar (who
## picks, selected card rules, "Prendre cette carte") and the roster column.
## Pure view: the garage screen drives it.

signal pick_pressed

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const GarageMarket := preload("res://ui/screens/common/garage_market.gd")
const GarageRoster := preload("res://ui/screens/common/garage_roster.gd")
const GarageOrder := preload("res://ui/screens/common/garage_order.gd")

var order: GarageOrder
var market: GarageMarket
var roster: GarageRoster
var pick_button: KitButton
var _who_dot: ColorRect
var _who: Label
var _detail_title: Label
var _detail_text: Label


func _init() -> void:
	add_theme_constant_override(&"separation", 18)
	var left := Ui.vbox(12)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(left)
	order = GarageOrder.new()
	left.add_child(order)
	var market_box := CenterContainer.new()
	market_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lift_room := MarginContainer.new()
	lift_room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lift_room.add_theme_constant_override(&"margin_top", 14)
	lift_room.add_child(market_box)
	left.add_child(lift_room)
	market = GarageMarket.new()
	market.custom_minimum_size = Vector2(810, 0)
	market_box.add_child(market)
	left.add_child(_action_bar())
	roster = GarageRoster.new()
	roster.custom_minimum_size = Vector2(356, 0)
	add_child(roster)


func _action_bar() -> Control:
	var bar := Ui.panel(&"Raised", 12)
	bar.custom_minimum_size = Vector2(0, 74)
	var row := Ui.hbox(14)
	bar.add_child(row)
	_who_dot = ColorRect.new()
	_who_dot.custom_minimum_size = Vector2(6, 44)
	_who_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_who_dot)
	_who = Ui.label("", &"Heading", Look.FS_M)
	_who.custom_minimum_size = Vector2(190, 0)
	_who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_who)
	row.add_child(VSeparator.new())
	var detail := Ui.vbox(0)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.alignment = BoxContainer.ALIGNMENT_CENTER
	_detail_title = Ui.label("", &"Heading", Look.FS_M, Look.MUSTARD)
	detail.add_child(_detail_title)
	_detail_text = Ui.label("", &"", Look.FS_XS, Look.TEXT_MUTED)
	_detail_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_text.max_lines_visible = 3
	detail.add_child(_detail_text)
	row.add_child(detail)
	pick_button = KitButton.make(Txt.UI.GARAGE_PICK, KitButton.Variant.PRIMARY, &"check", "Entrée")
	pick_button.custom_minimum_size = Vector2(220, 48)
	pick_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pick_button.pressed.connect(func() -> void: pick_pressed.emit())
	row.add_child(pick_button)
	return bar


## "À Léa de choisir" in the picker's colour.
func set_picker(text: String, color: Color) -> void:
	_who.text = text
	_who.add_theme_color_override(&"font_color", color.lightened(0.15))
	_who_dot.color = color


## Rules of the selected card, or a hint when nothing is selected.
func set_detail(card: Dictionary, hint: String) -> void:
	if card.is_empty():
		_detail_title.text = ""
		_detail_title.visible = false
		_detail_text.text = hint
		return
	_detail_title.visible = true
	_detail_title.text = Txt.card_title(str(card.get("def", "")))
	_detail_text.text = Txt.card_rules(card).replace("\n", " · ")
