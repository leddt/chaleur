extends PanelContainer
## Pick-order strip of the Garage draft: "Ronde 2/3 · De l'avant vers
## l'arrière" and the drivers in pick order (done ✓, current filled, next).

const Ui := preload("res://ui/screens/common/ui_bits.gd")

var _round: Label
var _hint: Label
var _chain: HBoxContainer


func _init() -> void:
	theme_type_variation = &"Glass"
	var row := Ui.hbox(14)
	add_child(row)
	var titles := Ui.vbox(0)
	_round = Ui.label("", &"Heading", Look.FS_L)
	titles.add_child(_round)
	_hint = Ui.label("", &"Caption", Look.FS_S, Look.TEXT_MUTED)
	titles.add_child(_hint)
	row.add_child(titles)
	row.add_child(VSeparator.new())
	_chain = Ui.hbox(6)
	_chain.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chain.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(_chain)


## [param order] = pick order (player ids), [param picked] = who already
## picked this round, [param picker] = who picks now (-1 none).
func set_state(round_number: int, rounds: int, order: Array, picked: Array[int], picker: int) -> void:
	_round.text = Txt.UI.garage_round(round_number, rounds)
	_hint.text = Txt.UI.garage_order_hint(round_number)
	for c in _chain.get_children():
		c.queue_free()
	for i in order.size():
		var p := int(order[i])
		if i > 0:
			_chain.add_child(Ui.icon(&"arrow_right", 16, Look.TEXT_FAINT))
		_chain.add_child(_chip(p, p == picker, p in picked))


func _chip(p: int, current: bool, done: bool) -> Control:
	var s := Session.seat(p)
	var color := Palette.player_color(s.color_index) if s != null else Look.MUSTARD
	var chip := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(Look.RADIUS_S)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	sb.bg_color = color if current else Color(color, 0.12)
	sb.set_border_width_all(2)
	sb.border_color = color if not done else Color(color, 0.4)
	chip.add_theme_stylebox_override(&"panel", sb)
	var row := Ui.hbox(4)
	chip.add_child(row)
	if done:
		row.add_child(Ui.icon(&"check", 14, Look.SUCCESS))
	var driver := s.name if s != null else "?"
	var l := Ui.label(driver, &"", Look.FS_S, Palette.text_on(color) if current else (Look.TEXT_MUTED if done else Look.TEXT))
	row.add_child(l)
	return chip
