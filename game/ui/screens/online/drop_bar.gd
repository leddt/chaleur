extends PanelContainer
## Host only, persistent while dropped players are waited for (after
## "Attendre", or with no automatic takeover): one row per seat, "Léa a perdu
## la connexion" + "Confier à un ordinateur" (Net.give_seat_to_bot). Bottom
## right of the screen; OnlineWatch refreshes it. The race screen shows the
## same choice in its action panel instead (OnlineWatch.use_bar = false).

signal hand_over(seat: int)

const Ui := preload("res://ui/screens/common/ui_bits.gd")

var rows: VBoxContainer


func _init() -> void:
	theme_type_variation = &"ModalPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = -32
	offset_right = -32
	offset_top = -110
	offset_bottom = -110
	z_index = 50
	var col := Ui.vbox(8)
	add_child(col)
	var tip := Ui.hint(Txt.Net.DROP_BAR_TIP, 320)
	col.add_child(tip)
	rows = Ui.vbox(6)
	col.add_child(rows)
	visible = false


## [param seats]: seat -> [name, colour] of the dropped seats waited for.
func show_seats(seats: Dictionary) -> void:
	for c in rows.get_children():
		rows.remove_child(c)
		c.queue_free()
	for seat: int in seats:
		var row := Ui.hbox(10)
		row.add_child(Ui.icon(&"warning", 22, seats[seat][1]))
		var name_label := Ui.label(Txt.Net.offline_title([seats[seat][0]]), &"", Look.FS_M)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var b := KitButton.make(Txt.Net.DROP_HAND_OVER, KitButton.Variant.PRIMARY, &"bot")
		b.pressed.connect(func() -> void: hand_over.emit(seat))
		row.add_child(b)
		rows.add_child(row)
	visible = not seats.is_empty()
	reset_size()
