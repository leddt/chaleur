extends HBoxContainer
## The chosen track on the race preparation screens (circuit_panel.gd):
## name, « Officiel » / « Perso » badge ([member badge_slot]), stats, and « Changer » (T)
## opening the TrackPickerDialog. Read-only for lobby clients (no button,
## the host's player track is flagged as received from the host).

## The player picked another track in the dialog.
signal track_picked(track_id: String)
## The player asked to create a track from the dialog's empty state.
signal create_requested

const Row := preload("res://ui/kit/track_picker_row.gd")

var change_button: KitButton
var editable := true
## Offer « Créer un circuit » in the dialog's empty state (not in the lobby).
var allow_create := true
var name_label: Label
var stats_label: Label
## « Officiel » / « Perso » badge of the shown track (placed by the owner).
var badge_slot: HBoxContainer
var _current_id := ""
var _picking := false


func _init() -> void:
	add_theme_constant_override(&"separation", 10)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 8)
	col.add_child(top)
	name_label = Label.new()
	name_label.theme_type_variation = &"Heading"
	name_label.add_theme_font_size_override(&"font_size", Look.FS_L)
	# Long names wrap on two lines (narrow lobby panel) before any ellipsis.
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.max_lines_visible = 2
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.custom_minimum_size = Vector2(120, 0)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	# Not in this row: the owner places it (CIRCUIT panel: its title row), so
	# the name keeps the whole width next to « Changer ».
	badge_slot = HBoxContainer.new()
	badge_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stats_label = Label.new()
	stats_label.theme_type_variation = &"Muted"
	stats_label.add_theme_font_size_override(&"font_size", Look.FS_S)
	col.add_child(stats_label)
	change_button = KitButton.make(Txt.Tracks.PICKER_CHANGE, KitButton.Variant.SECONDARY, &"flag", "T")
	change_button.tooltip_text = Txt.Tracks.PICKER_CHANGE_TOOLTIP
	change_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	change_button.pressed.connect(open_picker)
	add_child(change_button)


func set_editable(on: bool) -> void:
	editable = on
	change_button.visible = on


## Shows a library track ([param laps] for the stats; 0 = its default).
func show_info(info: TrackInfo, laps: int = 0) -> void:
	if info == null:
		show_track("", "", true, "")
		return
	show_track(info.id, info.name, info.is_builtin,
			Txt.Tracks.stats_line(info.space_count, info.corner_count, laps if laps > 0 else info.default_laps))


## Shows any track (a lobby client may not have the host's file).
func show_track(track_id: String, track_name: String, is_builtin: bool, stats: String) -> void:
	_current_id = track_id
	name_label.text = track_name
	stats_label.text = stats
	for c in badge_slot.get_children():
		badge_slot.remove_child(c)
		c.queue_free()
	if track_id == "":
		return
	badge_slot.add_child(Row.kind_chip(is_builtin))
	var tip := Txt.Tracks.kind_tooltip(is_builtin)
	if not is_builtin and not editable:
		tip = Txt.Tracks.FROM_HOST_TOOLTIP
	name_label.tooltip_text = "%s\n%s" % [track_name, tip]
	badge_slot.tooltip_text = name_label.tooltip_text
	name_label.mouse_filter = Control.MOUSE_FILTER_PASS


func current_id() -> String:
	return _current_id


## « Changer »: the picker dialog (once at a time).
func open_picker() -> void:
	if not editable or _picking or not is_visible_in_tree():
		return
	_picking = true
	var id: String = await TrackPickerDialog.pick(self, _current_id, allow_create)
	_picking = false
	if id == TrackPickerDialog.CREATE:
		create_requested.emit()
	elif id != "" and id != _current_id:
		track_picked.emit(id)
