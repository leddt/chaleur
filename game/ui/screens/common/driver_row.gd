extends PanelContainer
## One line of the driver table (local setup and online lobby, DESIGN §17):
## colour swatch, name, type, level, handicap, online state, remove / kick.
## Shows a row dictionary (keys: driver_table.gd); a cell is an input when its
## `edit_*` flag is set, plain text otherwise. Flat: no card, a thin divider
## under the line; « toi » = mustard bar on the left + a light tint.

signal name_edited(index: int, text: String)
signal name_committed(index: int, text: String)
signal color_pressed(index: int)
signal kind_pressed(index: int)
signal level_picked(index: int, level: int)
signal handicap_picked(index: int, handicap: int)
signal action_pressed(index: int, kick: bool)

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const Cells := preload("res://ui/screens/common/driver_cells.gd")
const NAME_MAX := 14

var index := 0
var data: Dictionary = {}
var name_edit: LineEdit
var name_label: Label
var kind_button: KitButton
var level_option: OptionButton
var handicap_option: OptionButton
var action_button: KitButton
var swatch: Button
var _bar: ColorRect
var _tag: Label
var _kind_text: HBoxContainer
var _level_text: Label
var _handicap_text: Label
var _state: HBoxContainer
var _action_slot: Control
## Column -> its cell (keys of driver_table.gd heads), for the alignment.
var cells: Dictionary = {}
## Last name sent by name_committed: Enter then the focus loss send it once.
var _committed := ""


func _init() -> void:
	add_theme_stylebox_override(&"panel", Cells.row_style(false))
	var row := Ui.hbox(Cells.SEP)
	add_child(row)
	_bar = ColorRect.new()
	_bar.custom_minimum_size = Vector2(Cells.BAR, Cells.ROW_H)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_bar)
	swatch = Cells.swatch()
	swatch.pressed.connect(func() -> void: color_pressed.emit(index))
	row.add_child(swatch)
	cells["color"] = swatch
	cells["name"] = _name_cell()
	row.add_child(cells["name"])
	var kind_slot := Cells.slot(Cells.COL_KIND)
	kind_button = KitButton.make("", KitButton.Variant.SECONDARY)
	kind_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	kind_button.clip_text = true
	kind_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kind_button.pressed.connect(func() -> void: kind_pressed.emit(index))
	kind_button.ready.connect(Cells.compact.bind(kind_button, &"SecondaryButton", Cells.PAD_BUTTON), CONNECT_ONE_SHOT)
	kind_slot.add_child(kind_button)
	_kind_text = Cells.icon_text()
	kind_slot.add_child(_kind_text)
	# « TOI » / « HÔTE » sits at the end of the type cell: the name keeps its width.
	_tag = Ui.label("", &"Eyebrow")
	_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tag.add_theme_color_override(&"font_color", Look.MUSTARD)
	kind_slot.add_child(_tag)
	row.add_child(kind_slot)
	cells["kind"] = kind_slot
	var level_slot := Cells.slot(Cells.COL_LEVEL)
	level_option = Cells.option([Txt.UI.bot_level_name(0), Txt.UI.bot_level_name(1), Txt.UI.bot_level_name(2)])
	level_option.item_selected.connect(func(i: int) -> void: level_picked.emit(index, i))
	level_slot.add_child(level_option)
	_level_text = Cells.text()
	level_slot.add_child(_level_text)
	row.add_child(level_slot)
	cells["level"] = level_slot
	var handicap_slot := Cells.slot(Cells.COL_HANDICAP)
	handicap_option = Cells.option([Txt.UI.handicap_label(0), Txt.UI.handicap_label(1), Txt.UI.handicap_label(2)])
	handicap_option.tooltip_text = Txt.UI.SETUP_HANDICAP_HINT
	handicap_option.item_selected.connect(func(i: int) -> void: handicap_picked.emit(index, i))
	handicap_slot.add_child(handicap_option)
	_handicap_text = Cells.text()
	handicap_slot.add_child(_handicap_text)
	row.add_child(handicap_slot)
	cells["handicap"] = handicap_slot
	cells["state"] = Cells.slot(Cells.COL_STATE)
	_state = Cells.icon_text()
	cells["state"].add_child(_state)
	row.add_child(cells["state"])
	_action_slot = Cells.slot(Cells.COL_ACTION)
	action_button = KitButton.make("", KitButton.Variant.GHOST, &"cross")
	action_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_button.pressed.connect(func() -> void: action_pressed.emit(index, str(data.get("action", "")) == "kick"))
	_action_slot.add_child(action_button)
	row.add_child(_action_slot)
	cells["action"] = _action_slot


func _name_cell() -> Control:
	var cell := Ui.hbox(8)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit = LineEdit.new()
	name_edit.max_length = NAME_MAX
	name_edit.placeholder_text = Txt.UI.SETUP_NAME
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.custom_minimum_size = Vector2(96, 0)
	Cells.compact(name_edit, &"LineEdit", [10.0, 10.0])
	name_edit.text_changed.connect(func(t: String) -> void: name_edited.emit(index, t))
	name_edit.text_submitted.connect(func(t: String) -> void:
		_commit(t)
		name_edit.release_focus())
	name_edit.focus_exited.connect(func() -> void: _commit(name_edit.text))
	cell.add_child(name_edit)
	name_label = Cells.text(Look.FS_M, Look.TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.clip_text = true
	cell.add_child(name_label)
	return cell


func _commit(text: String) -> void:
	if text == _committed:
		return
	_committed = text
	name_committed.emit(index, text)


## Shows row [param i]; [param state] / [param actions]: the online state and
## remove columns are shown (same flags as the table's column heads).
func show_row(i: int, d: Dictionary, state: bool, actions: bool) -> void:
	index = i
	data = d
	var kind := str(d.get("kind", "human"))
	var open := kind == "open"
	var me := bool(d.get("me", false))
	add_theme_stylebox_override(&"panel", Cells.row_style(me))
	_bar.color = Look.MUSTARD if me else Color.TRANSPARENT
	Cells.paint_swatch(swatch, int(d.get("color_index", 0)), open, bool(d.get("edit_color", false)))
	_show_name(d, open)
	_show_kind(kind, bool(d.get("edit_kind", false)))
	var bot := kind == "bot"
	var level := clampi(int(d.get("bot_level", SeatInfo.BALANCED)), 0, 2)
	level_option.visible = bot and bool(d.get("edit_level", false))
	level_option.select(level)
	level_option.tooltip_text = Txt.UI.bot_level_hint(level)
	_level_text.visible = not level_option.visible
	# Only a computer has a level: the cell stays empty for everyone else.
	_level_text.text = Txt.UI.bot_level_name(level) if bot else ""
	_level_text.add_theme_color_override(&"font_color", Look.TEXT)
	_level_text.tooltip_text = Txt.UI.bot_level_hint(level) if bot else ""
	var handicap := clampi(int(d.get("handicap", 0)), 0, RaceConfig.MAX_HANDICAP)
	handicap_option.visible = bool(d.get("edit_handicap", false))
	handicap_option.select(handicap)
	_handicap_text.visible = not handicap_option.visible
	_handicap_text.text = Txt.UI.handicap_label(handicap)
	_handicap_text.add_theme_color_override(&"font_color", Look.TEXT if handicap > 0 else Look.TEXT_FAINT)
	cells["state"].visible = state
	Cells.show_state(_state, str(d.get("state", "")))
	_action_slot.visible = actions
	_show_action(str(d.get("action", "")), str(d.get("action_block", "")))


func _show_name(d: Dictionary, open: bool) -> void:
	var editable := bool(d.get("edit_name", false))
	name_edit.visible = editable
	name_label.visible = not editable
	var text := str(d.get("name", ""))
	# Never rewrite the field under the player's caret (lobby refreshes).
	if editable and not name_edit.has_focus():
		if name_edit.text != text:
			name_edit.text = text
		_committed = text
	name_edit.tooltip_text = str(d.get("name_tip", Txt.UI.SETUP_NAME_PLACEHOLDER))
	name_label.text = "—" if open else text
	name_label.add_theme_color_override(&"font_color", Look.TEXT_FAINT if open else Look.TEXT)
	_tag.text = str(d.get("tag", "")).to_upper()
	_tag.visible = _tag.text != ""


func _show_kind(kind: String, editable: bool) -> void:
	var bot := kind == "bot"
	kind_button.visible = editable
	_kind_text.visible = not editable
	kind_button.text = Txt.UI.SEAT_BOT if bot else Txt.UI.SEAT_HUMAN
	kind_button.icon_name = &"bot" if bot else &"human"
	kind_button.tooltip_text = Txt.UI.setup_kind_tip(bot)
	var shown: Array = Cells.kind_display(kind)
	Cells.set_icon_text(_kind_text, shown[0], shown[1], Look.TEXT_FAINT if kind == "open" else Look.TEXT)
	_kind_text.tooltip_text = Txt.Net.REMOTE_TIP if kind == "remote" else ""


func _show_action(action: String, block: String) -> void:
	action_button.modulate.a = 1.0 if action != "" else 0.0
	action_button.mouse_filter = Control.MOUSE_FILTER_STOP if action != "" else Control.MOUSE_FILTER_IGNORE
	var tint := Look.DANGER if action == "kick" else Look.TEXT_MUTED
	for key: StringName in [&"icon_normal_color", &"icon_focus_color"]:
		action_button.add_theme_color_override(key, tint)
	action_button.tooltip_text = Txt.Net.KICK_TIP if action == "kick" else Txt.UI.SETUP_REMOVE_SEAT
	action_button.set_disabled_reason(block if action != "" else "")
	# Rows are reused: a row that gets an action back must be focusable again.
	var usable := action != "" and block == ""
	action_button.focus_mode = Control.FOCUS_ALL if usable else Control.FOCUS_NONE
