extends VBoxContainer
## Garage review (phase GARAGE_REVIEW): every car's 3 upgrades, and a
## "Prêt pour le départ" button per local human; computers are ready at once.

signal ready_pressed(player: int)

const Ui := preload("res://ui/screens/common/ui_bits.gd")

var _status: Dictionary[int, Control] = {}
var _buttons: Dictionary[int, KitButton] = {}
var _waits: Dictionary[int, Label] = {}
var _grid: GridContainer
var _footer: Label


func _init() -> void:
	add_theme_constant_override(&"separation", 14)
	var head := Ui.hbox(14)
	head.add_child(Ui.icon(&"check", 34, Look.SUCCESS))
	var titles := Ui.vbox(0)
	titles.add_child(Ui.label(Txt.UI.GARAGE_REVIEW_TITLE, &"Title", Look.FS_XXL))
	titles.add_child(Ui.label(Txt.UI.GARAGE_REVIEW_HINT, &"Muted", Look.FS_M))
	head.add_child(titles)
	add_child(head)
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(center)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override(&"h_separation", 16)
	_grid.add_theme_constant_override(&"v_separation", 16)
	center.add_child(_grid)
	_footer = Ui.label("", &"Muted", Look.FS_M)
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_footer)


## Builds one panel per seat from the drafted cards.
func setup(seat_list: Array[SeatInfo], drafted: Array, ready_list: Array, local: Array[int]) -> void:
	for c in _grid.get_children():
		c.queue_free()
	_status.clear()
	_buttons.clear()
	_waits.clear()
	var n := seat_list.size()
	_grid.columns = 2 if n == 4 else mini(n, 3)
	var size_id := CardView.Size.M if n <= 3 else CardView.Size.S
	for p in n:
		_grid.add_child(_panel(p, seat_list[p], drafted[p] if p < drafted.size() else [], size_id, p in local))
	refresh(ready_list)


## Marks ready players; updates the footer.
func refresh(ready_list: Array) -> void:
	for p: int in _status:
		var done := p in ready_list
		_status[p].visible = done
		if _buttons.has(p):
			_buttons[p].visible = not done
		if _waits.has(p):
			_waits[p].visible = not done
	var waiting := _status.size() - ready_list.size()
	_footer.text = Txt.UI.garage_waiting(waiting)


func button_of(p: int) -> KitButton:
	return _buttons.get(p)


func _panel(p: int, s: SeatInfo, cards: Array, size_id: CardView.Size, local: bool) -> Control:
	var color := Palette.player_color(s.color_index)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Look.SURFACE
	sb.set_corner_radius_all(Look.RADIUS_L)
	sb.border_width_top = 6
	sb.border_color = color
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 8
	for side: int in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		sb.set_content_margin(side, 14)
	panel.add_theme_stylebox_override(&"panel", sb)
	var col := Ui.vbox(10)
	panel.add_child(col)
	var top := Ui.hbox(8)
	top.add_child(Ui.icon(&"bot" if s.is_bot() else &"human", 20, color))
	var name_label := Ui.label(s.name, &"Heading", Look.FS_L)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	col.add_child(top)
	var row := Ui.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for card: Variant in cards:
		var v := CardView.make(card as Dictionary, size_id)
		v.hover_lift = false
		row.add_child(v)
	col.add_child(row)
	var foot := Control.new()
	foot.custom_minimum_size = Vector2(0, 44)
	col.add_child(foot)
	var ok := Ui.hbox(6)
	ok.alignment = BoxContainer.ALIGNMENT_CENTER
	ok.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ok.add_child(Ui.icon(&"check", 22, Look.SUCCESS))
	ok.add_child(Ui.label(Txt.UI.GARAGE_IS_READY, &"Heading", Look.FS_M, Look.SUCCESS))
	foot.add_child(ok)
	_status[p] = ok
	if local:
		var b := KitButton.make(Txt.UI.GARAGE_READY, KitButton.Variant.PRIMARY, &"flag")
		b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		b.pressed.connect(func() -> void: ready_pressed.emit(p))
		foot.add_child(b)
		_buttons[p] = b
	else:
		var wait := Ui.label(Txt.UI.GARAGE_BOT_CHECKING if s.is_bot() else Txt.UI.GARAGE_WAITING_READY, &"Muted", Look.FS_S)
		wait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		wait.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		foot.add_child(wait)
		_waits[p] = wait
	return panel
