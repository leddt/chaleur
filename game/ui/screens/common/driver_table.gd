extends VBoxContainer
## The driver table shared by the local setup and the online lobby
## (DESIGN §17): « PILOTES · n/6 » with the « Ajouter » group, the column
## heads, then one flat driver_row.gd per seat. Widgets only: the screen
## turns the signals into model edits (setup) or lobby requests (online).
##
## Row dictionary ([method show_rows]): `name`, `color_index`, `kind`
## ("human" on this device | "bot" | "remote" another device | "open" online
## place nobody holds), `bot_level`, `handicap`; `me` (« toi » highlight),
## `tag` (small caps after the name: "toi", "hôte"), `state` (online:
## "ready" | "not_ready" | "offline" | "waiting"), `edit_name`, `edit_color`,
## `edit_kind`, `edit_level`, `edit_handicap` (input vs plain text),
## `name_tip`, `action` ("" | "remove" | "kick") and `action_block` (why
## the action is disabled, "" = enabled).

signal name_edited(index: int, text: String)
signal name_committed(index: int, text: String)
signal color_pressed(index: int)
signal kind_pressed(index: int)
signal level_picked(index: int, level: int)
signal handicap_picked(index: int, handicap: int)
signal remove_pressed(index: int)
signal kick_pressed(index: int)
## « Ajouter » group: "human" | "bot" | "remote".
signal add_pressed(kind: String)

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const Cells := preload("res://ui/screens/common/driver_cells.gd")
const DriverRow := preload("res://ui/screens/common/driver_row.gd")
const _ADD_ICONS := {"human": &"human", "bot": &"bot", "remote": &"network"}

## kind -> KitButton of the « Ajouter » group.
var add_buttons: Dictionary = {}
var rows_box: VBoxContainer
var show_state := false
var show_actions := true
## Column key (driver_row.gd `cells`) -> its head label.
var heads: Dictionary = {}
var _title: Label
var _add_group: HBoxContainer


## [param add_kinds]: buttons of the « Ajouter » group (empty: no group);
## [param state]: online « État » column; [param actions]: remove column.
func build(add_kinds: Array[String], state: bool, actions: bool) -> void:
	show_state = state
	show_actions = actions
	add_theme_constant_override(&"separation", 8)
	var head := Ui.hbox(10)
	head.custom_minimum_size = Vector2(0, 40)
	head.add_child(Ui.icon(&"human", 18, Look.MUSTARD))
	_title = Ui.label("", &"Eyebrow")
	_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_title)
	head.add_child(Ui.spacer())
	_add_group = Ui.hbox(6)
	if not add_kinds.is_empty():
		var lead := Ui.label(Txt.UI.SETUP_ADD.to_upper(), &"Eyebrow")
		lead.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_add_group.add_child(lead)
	for kind in add_kinds:
		var text := Txt.Net.ADD_REMOTE if kind == "remote" else (Txt.UI.SEAT_BOT if kind == "bot" else Txt.UI.SEAT_HUMAN)
		var b := KitButton.make(text, KitButton.Variant.SECONDARY, _ADD_ICONS[kind])
		b.tooltip_text = {"human": Txt.UI.SETUP_ADD_HUMAN_TIP, "bot": Txt.UI.SETUP_ADD_BOT_TIP,
				"remote": Txt.Net.ADD_REMOTE_TIP}[kind]
		b.pressed.connect(func() -> void: add_pressed.emit(kind))
		_add_group.add_child(b)
		add_buttons[kind] = b
	head.add_child(_add_group)
	add_child(head)
	add_child(_heads())
	rows_box = Ui.vbox(0)
	add_child(rows_box)


## Shows [param rows] (one dictionary per seat, keys above); rows are reused.
## [param block_add]: why « Ajouter » is disabled ("" = enabled).
func show_rows(rows: Array[Dictionary], block_add: String = "") -> void:
	_title.text = Txt.UI.setup_seat_count(rows.size(), RaceConfig.MAX_PLAYERS).to_upper()
	for b: KitButton in add_buttons.values():
		b.set_disabled_reason(block_add)
	while rows_box.get_child_count() > rows.size():
		var last := rows_box.get_child(rows_box.get_child_count() - 1)
		rows_box.remove_child(last)
		last.queue_free()
	while rows_box.get_child_count() < rows.size():
		rows_box.add_child(_new_row())
	for i in rows.size():
		(rows_box.get_child(i) as DriverRow).show_row(i, rows[i], show_state, show_actions)


func row(i: int) -> DriverRow:
	return rows_box.get_child(i) as DriverRow if i >= 0 and i < rows_box.get_child_count() else null


func row_count() -> int:
	return rows_box.get_child_count()


func _new_row() -> DriverRow:
	var r := DriverRow.new()
	r.name_edited.connect(func(i: int, t: String) -> void: name_edited.emit(i, t))
	r.name_committed.connect(func(i: int, t: String) -> void: name_committed.emit(i, t))
	r.color_pressed.connect(func(i: int) -> void: color_pressed.emit(i))
	r.kind_pressed.connect(func(i: int) -> void: kind_pressed.emit(i))
	r.level_picked.connect(func(i: int, v: int) -> void: level_picked.emit(i, v))
	r.handicap_picked.connect(func(i: int, v: int) -> void: handicap_picked.emit(i, v))
	r.action_pressed.connect(func(i: int, kick: bool) -> void:
		if kick:
			kick_pressed.emit(i)
		else:
			remove_pressed.emit(i))
	return r


## Column titles aligned on driver_row.gd's cells.
func _heads() -> Control:
	var row := Ui.hbox(Cells.SEP)
	var spec := [["", "", Cells.BAR], ["color", Txt.UI.SETUP_COLOR, Cells.COL_COLOR],
			["name", Txt.UI.SETUP_NAME, -1.0], ["kind", Txt.UI.SETUP_DRIVER, Cells.COL_KIND],
			["level", Txt.UI.SETUP_LEVEL, Cells.COL_LEVEL], ["handicap", Txt.UI.SETUP_HANDICAP, Cells.COL_HANDICAP]]
	if show_state:
		spec.append(["state", Txt.UI.SETUP_STATE, Cells.COL_STATE])
	if show_actions:
		spec.append(["action", "", Cells.COL_ACTION])
	for s: Array in spec:
		var l := Ui.label(str(s[1]).to_upper(), &"Eyebrow")
		l.clip_text = true
		if float(s[2]) < 0.0:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			l.custom_minimum_size = Vector2(float(s[2]), 0)
		if str(s[0]) == "handicap":
			l.tooltip_text = Txt.UI.SETUP_HANDICAP_HINT
			l.mouse_filter = Control.MOUSE_FILTER_STOP
		if str(s[0]) != "":
			heads[str(s[0])] = l
		row.add_child(l)
	var m := MarginContainer.new()
	m.add_theme_constant_override(&"margin_right", 4)
	m.add_child(row)
	return m
