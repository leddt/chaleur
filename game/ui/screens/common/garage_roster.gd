extends PanelContainer
## "Écuries" column of the Garage draft: one row per driver (colour, name,
## human / computer, the upgrades already taken as chips, 3 slots). The
## current picker's row is highlighted.

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const CardChip := preload("res://ui/screens/common/card_chip.gd")
const SLOTS := 3

var _rows: Array[PanelContainer] = []
var _chips: Array[GridContainer] = []
var _status: Array[Label] = []
var _picks: Array[int] = []
var _list: VBoxContainer


func _init() -> void:
	var col := Ui.vbox(10)
	add_child(col)
	col.add_child(Ui.section_title(Txt.UI.GARAGE_ROSTER, &"car"))
	_list = Ui.vbox(8)
	col.add_child(_list)


## One row per seat; [param drafted] = cards already taken per player.
func setup(seat_list: Array[SeatInfo], drafted: Array) -> void:
	for c in _list.get_children():
		c.queue_free()
	_rows.clear()
	_chips.clear()
	_status.clear()
	_picks.clear()
	for p in seat_list.size():
		_add_row(seat_list[p])
		var cards: Array = drafted[p] if p < drafted.size() else []
		for card: Variant in cards:
			add_pick(p, card as Dictionary, false)


func _add_row(s: SeatInfo) -> void:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override(&"panel", _row_style(Palette.player_color(s.color_index), false))
	var col := Ui.vbox(4)
	row.add_child(col)
	var top := Ui.hbox(8)
	top.add_child(Ui.icon(&"bot" if s.is_bot() else (&"network" if s.is_remote() else &"human"), 18, Look.TEXT_MUTED))
	var name_label := Ui.label(s.name, &"Heading", Look.FS_M)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(name_label)
	var status := Ui.label("", &"Caption", Look.FS_S, Look.TEXT_MUTED)
	top.add_child(status)
	col.add_child(top)
	var grid := GridContainer.new()
	grid.columns = SLOTS
	grid.add_theme_constant_override(&"h_separation", 6)
	for i in SLOTS:
		var empty: PanelContainer = CardChip.new()
		empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(empty)
	col.add_child(grid)
	_list.add_child(row)
	_rows.append(row)
	_chips.append(grid)
	_status.append(status)
	_picks.append(0)


## Global rect of the next free slot of player [param p] (pick flight target).
func next_slot_rect(p: int) -> Rect2:
	if p < 0 or p >= _chips.size():
		return Rect2()
	var i := mini(_picks[p], SLOTS - 1)
	return (_chips[p].get_child(i) as Control).get_global_rect()


## Fills the next slot of [param p] with [param card].
func add_pick(p: int, card: Dictionary, animate: bool = true) -> void:
	if p < 0 or p >= _chips.size() or _picks[p] >= SLOTS:
		return
	var grid := _chips[p]
	var old := grid.get_child(_picks[p])
	var chip: PanelContainer = CardChip.new()
	chip.card = card
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(chip)
	grid.move_child(chip, _picks[p])
	old.queue_free()
	grid.remove_child(old)
	_picks[p] += 1
	if animate:
		chip.pivot_offset = Vector2(40, 16)
		chip.scale = Vector2.ONE * 1.25
		create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
				.tween_property(chip, ^"scale", Vector2.ONE, Look.motion(Look.T_MED))


## Highlights the picker's row; [param picked_this_round] get a check.
func set_turn(picker: int, picked_this_round: Array[int], picking_text: String) -> void:
	for p in _rows.size():
		var color := Palette.player_color(Session.seat(p).color_index) if Session.seat(p) != null else Look.MUSTARD
		var active := p == picker
		_rows[p].add_theme_stylebox_override(&"panel", _row_style(color, active))
		if active:
			_status[p].text = picking_text
			_status[p].add_theme_color_override(&"font_color", Look.MUSTARD)
		elif p in picked_this_round:
			_status[p].text = Txt.UI.GARAGE_PICKED
			_status[p].add_theme_color_override(&"font_color", Look.SUCCESS)
		else:
			_status[p].text = ""


func _row_style(color: Color, active: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Look.SURFACE_HI if active else Look.SURFACE_LO
	sb.set_corner_radius_all(Look.RADIUS_M)
	sb.border_width_left = 6
	sb.border_color = color
	if active:
		sb.set_border_width_all(2)
		sb.border_width_left = 6
		sb.border_color = color
	sb.content_margin_left = 14
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb
