extends PanelContainer
## One seat line of the setup screen: colour swatch (click = next free
## colour), name, Humain / Ordinateur toggle, bot level, handicap, remove.
## Edits go straight into the SetupModel; [signal changed] tells the screen.

signal changed
signal remove_requested(index: int)

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const SetupModel := preload("res://ui/screens/common/setup_model.gd")
const COL_KIND := 136.0
const COL_LEVEL := 136.0
## Wide enough for "−2 Chaleur" plus the dropdown arrow.
const COL_HANDICAP := 160.0

var index := 0
var model: SetupModel
var name_edit: LineEdit
var kind_button: KitButton
var level_option: OptionButton
var handicap_option: OptionButton
var remove_button: KitButton
var _swatch: Button
var _number: Label
var _human_note: Label


func setup(p_model: SetupModel, p_index: int) -> void:
	model = p_model
	index = p_index
	theme_type_variation = &"Raised"
	var sb := get_theme_stylebox(&"panel", &"Raised").duplicate() as StyleBoxFlat
	if sb != null:
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		sb.content_margin_left = 12
		sb.content_margin_right = 8
		add_theme_stylebox_override(&"panel", sb)
	var row := Ui.hbox(8)
	add_child(row)
	_number = Ui.label(str(index + 1), &"Heading", Look.FS_M, Look.TEXT_FAINT)
	_number.custom_minimum_size = Vector2(18, 0)
	_number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_number)
	_swatch = Button.new()
	_swatch.custom_minimum_size = Vector2(46, 38)
	_swatch.focus_mode = Control.FOCUS_ALL
	_swatch.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_swatch.pressed.connect(_on_color)
	row.add_child(_swatch)
	name_edit = LineEdit.new()
	name_edit.max_length = 14
	name_edit.placeholder_text = Txt.UI.SETUP_NAME
	name_edit.tooltip_text = Txt.UI.SETUP_NAME_PLACEHOLDER
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.text_changed.connect(func(t: String) -> void:
		model.set_seat(index, "name", t)
		changed.emit())
	row.add_child(name_edit)
	kind_button = KitButton.make("", KitButton.Variant.SECONDARY)
	kind_button.custom_minimum_size = Vector2(COL_KIND, 0)
	kind_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	kind_button.clip_text = true
	kind_button.pressed.connect(_on_kind)
	row.add_child(kind_button)
	var level_slot := Control.new()
	level_slot.custom_minimum_size = Vector2(COL_LEVEL, 0)
	row.add_child(level_slot)
	level_option = _option([Txt.UI.bot_level_name(0), Txt.UI.bot_level_name(1), Txt.UI.bot_level_name(2)])
	level_option.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	level_option.item_selected.connect(func(i: int) -> void:
		model.set_seat(index, "bot_level", i)
		_refresh_tooltips()
		changed.emit())
	level_slot.add_child(level_option)
	_human_note = Ui.label(Txt.UI.SETUP_HUMAN_NOTE, &"Caption", Look.FS_S, Look.TEXT_FAINT)
	_human_note.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_human_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_human_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_slot.add_child(_human_note)
	handicap_option = _option([Txt.UI.handicap_label(0), Txt.UI.handicap_label(1), Txt.UI.handicap_label(2)])
	handicap_option.custom_minimum_size = Vector2(COL_HANDICAP, 0)
	handicap_option.tooltip_text = Txt.UI.SETUP_HANDICAP_HINT
	handicap_option.item_selected.connect(func(i: int) -> void:
		model.set_seat(index, "handicap", i)
		changed.emit())
	row.add_child(handicap_option)
	remove_button = KitButton.make("", KitButton.Variant.GHOST, &"cross")
	remove_button.tooltip_text = Txt.UI.SETUP_REMOVE_SEAT
	remove_button.pressed.connect(func() -> void: remove_requested.emit(index))
	row.add_child(remove_button)
	refresh()


## Re-reads the seat from the model (name text is kept if unchanged).
func refresh() -> void:
	var s: Dictionary = model.seats[index]
	if name_edit.text != str(s["name"]):
		name_edit.text = str(s["name"])
	var color := Palette.player_color(int(s["color_index"]))
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color.lightened(0.12) if state == &"hover" else color
		sb.set_corner_radius_all(Look.RADIUS_S)
		if state == &"focus":
			sb.draw_center = false
			sb.set_border_width_all(2)
			sb.border_color = Look.SELECTION
			sb.expand_margin_left = 3
			sb.expand_margin_right = 3
			sb.expand_margin_top = 3
			sb.expand_margin_bottom = 3
		_swatch.add_theme_stylebox_override(state, sb)
	_swatch.icon = Icons.tex(&"car", 22, Palette.text_on(color))
	_swatch.tooltip_text = Txt.UI.setup_color_tip(Palette.player_color_name(int(s["color_index"])))
	var bot := str(s["kind"]) == "bot"
	kind_button.text = Txt.UI.SEAT_BOT if bot else Txt.UI.SEAT_HUMAN
	kind_button.icon_name = &"bot" if bot else &"human"
	level_option.visible = bot
	_human_note.visible = not bot
	level_option.select(int(s["bot_level"]))
	handicap_option.select(clampi(int(s["handicap"]), 0, 2))
	var seat_count: int = model.seats.size()
	remove_button.set_disabled_reason("" if seat_count > 1 else Txt.UI.SETUP_LAST_SEAT)
	_refresh_tooltips()


func _refresh_tooltips() -> void:
	var s: Dictionary = model.seats[index]
	level_option.tooltip_text = Txt.UI.bot_level_hint(int(s["bot_level"]))
	kind_button.tooltip_text = Txt.UI.setup_kind_tip(str(s["kind"]) == "bot")


func _option(items: Array) -> OptionButton:
	var o := OptionButton.new()
	for t: Variant in items:
		o.add_item(str(t))
	o.fit_to_longest_item = false
	o.clip_text = true
	return o


func _on_color() -> void:
	model.cycle_color(index)
	refresh()
	changed.emit()


func _on_kind() -> void:
	var s: Dictionary = model.seats[index]
	model.set_seat(index, "kind", "human" if str(s["kind"]) == "bot" else "bot")
	refresh()
	changed.emit()


## Column titles matching the row layout.
static func column_heads() -> Control:
	var row := Ui.hbox(8)
	var spec := [[Txt.UI.SETUP_COLOR, 72.0, false], [Txt.UI.SETUP_NAME, 0.0, true],
			[Txt.UI.SETUP_DRIVER, COL_KIND, false], [Txt.UI.SETUP_LEVEL, COL_LEVEL, false],
			[Txt.UI.SETUP_HANDICAP, COL_HANDICAP, false], ["", 44.0, false]]
	for s: Array in spec:
		var l := Ui.label(str(s[0]).to_upper(), &"Eyebrow")
		l.custom_minimum_size = Vector2(float(s[1]), 0)
		if s[2]:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if str(s[0]) == Txt.UI.SETUP_HANDICAP:
			l.tooltip_text = Txt.UI.SETUP_HANDICAP_HINT
			l.mouse_filter = Control.MOUSE_FILTER_STOP
		row.add_child(l)
	var m := MarginContainer.new()
	m.add_theme_constant_override(&"margin_left", 14)
	m.add_theme_constant_override(&"margin_right", 14)
	m.add_child(row)
	return m
