extends "res://ui/screens/common/screen_base.gd"
## "Course locale" setup (DESIGN §7): track with live preview, laps, 1–6
## seats, Garage options, seed. Validates through SetupModel, remembers the
## seats in Settings.last_seats, then Session.start_local → entry route.

const SetupModel := preload("res://ui/screens/common/setup_model.gd")
const SeatRow := preload("res://ui/screens/common/seat_row.gd")
const TrackPreview := preload("res://ui/screens/common/track_preview.gd")

var model := SetupModel.new()
var tracks: Array[TrackInfo] = []
var preview: TrackPreview
var start_button: KitButton
var seed_edit: LineEdit
var _rows: VBoxContainer
var _seat_title: Label
var _add_button: KitButton
var _track_info: Label
var _laps_row: HBoxContainer
var _track_row: HBoxContainer
var _garage_row: HBoxContainer
var _garage_hint: Label
var _pools: HBoxContainer
var _regular: CheckBox
var _advanced: CheckBox
var _status: Label
var _status_icon: TextureRect


func _build() -> void:
	set_header(Txt.UI.SETUP_TITLE, Txt.UI.SETUP_EYEBROW)
	music_context = &"lobby"
	tracks = TrackLibrary.list()
	model.load_seats(Settings.last_seats)
	if not tracks.is_empty():
		model.set_track(tracks[0].id, tracks[0].default_laps)
	var cols := Ui.hbox(20)
	body.add_child(cols)
	var left := Ui.vbox(16)
	left.custom_minimum_size = Vector2(400, 0)
	cols.add_child(left)
	left.add_child(_track_panel())
	left.add_child(_garage_panel())
	var right := Ui.vbox(16)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	right.add_child(_seats_panel())
	right.add_child(Ui.spacer(false))
	right.add_child(_footer())
	_rebuild_rows()
	_refresh()


func _entered() -> void:
	start_button.grab_focus()


func _track_panel() -> Control:
	var panel := Ui.titled_panel(Txt.UI.SETUP_TRACK, &"flag")
	var col: VBoxContainer = panel.get_child(0)
	var names: Array = tracks.map(func(t: TrackInfo) -> String: return t.name)
	_track_row = Ui.segmented(names, 0, _on_track)
	col.add_child(_track_row)
	preview = TrackPreview.new()
	preview.custom_minimum_size = Vector2(0, 178)
	col.add_child(preview)
	var row := Ui.hbox(10)
	_track_info = Ui.label("", &"Muted", Look.FS_S)
	_track_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_track_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_track_info)
	row.add_child(Ui.label(Txt.UI.SETUP_LAPS, &"", Look.FS_M))
	_laps_row = Ui.segmented(["1", "2", "3"], model.laps - 1, func(i: int) -> void:
		model.laps = i + 1
		_refresh())
	_laps_row.custom_minimum_size = Vector2(150, 0)
	row.add_child(_laps_row)
	col.add_child(row)
	return panel


func _garage_panel() -> Control:
	var panel := Ui.titled_panel(Txt.UI.SETUP_GARAGE, &"settings")
	var col: VBoxContainer = panel.get_child(0)
	_garage_row = Ui.segmented([Txt.UI.GARAGE_OFF, Txt.UI.GARAGE_DRAFT, Txt.UI.GARAGE_QUICK],
			SetupModel.GARAGE_MODES.find(model.garage_mode), func(i: int) -> void:
				model.garage_mode = SetupModel.GARAGE_MODES[i]
				_refresh())
	col.add_child(_garage_row)
	_garage_hint = Ui.hint("", 360)
	_garage_hint.custom_minimum_size = Vector2(360, 44)
	col.add_child(_garage_hint)
	_pools = Ui.hbox(18)
	_regular = _check(Txt.UI.GARAGE_REGULAR, model.pool_regular, func(on: bool) -> void: model.pool_regular = on)
	_advanced = _check(Txt.UI.GARAGE_ADVANCED, model.pool_advanced, func(on: bool) -> void: model.pool_advanced = on)
	_pools.add_child(_regular)
	_pools.add_child(_advanced)
	col.add_child(_pools)
	return panel


func _seats_panel() -> Control:
	var panel := Ui.titled_panel("", &"")
	var col: VBoxContainer = panel.get_child(0)
	col.get_child(0).queue_free()
	var top := Ui.hbox(10)
	top.add_child(Ui.icon(&"human", 18, Look.MUSTARD))
	_seat_title = Ui.label("", &"Eyebrow")
	_seat_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_seat_title)
	top.add_child(Ui.spacer())
	_add_button = KitButton.make(Txt.UI.SETUP_ADD_SEAT, KitButton.Variant.SECONDARY, &"plus", "+")
	_add_button.pressed.connect(_on_add)
	top.add_child(_add_button)
	col.add_child(top)
	col.add_child(SeatRow.column_heads())
	_rows = Ui.vbox(6)
	col.add_child(_rows)
	return panel


func _footer() -> Control:
	var bar := Ui.panel(&"Raised", 12)
	var row := Ui.hbox(12)
	bar.add_child(row)
	# The seed is an expert option: folded behind « Options avancées ».
	var seed_label := Ui.label(Txt.UI.SETUP_SEED_SHORT, &"", Look.FS_M)
	seed_edit = LineEdit.new()
	seed_edit.placeholder_text = Txt.UI.SETUP_SEED_RANDOM
	seed_edit.custom_minimum_size = Vector2(130, 0)
	seed_edit.tooltip_text = Txt.UI.SETUP_SEED_HINT
	seed_edit.text = model.seed_text
	seed_edit.text_changed.connect(func(t: String) -> void:
		model.seed_text = t
		_refresh())
	var advanced := KitButton.make(Txt.UI.SETUP_ADVANCED, KitButton.Variant.GHOST, &"settings")
	advanced.tooltip_text = Txt.UI.SETUP_SEED_HINT
	advanced.toggle_mode = true
	advanced.toggled.connect(func(on: bool) -> void:
		seed_label.visible = on
		seed_edit.visible = on)
	row.add_child(advanced)
	row.add_child(seed_label)
	row.add_child(seed_edit)
	advanced.button_pressed = model.seed_text.strip_edges() != ""
	seed_label.visible = advanced.button_pressed
	seed_edit.visible = advanced.button_pressed
	_status_icon = Ui.icon(&"info", 22, Look.TEXT_MUTED)
	row.add_child(_status_icon)
	_status = Ui.label("", &"", Look.FS_M)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(_status)
	start_button = KitButton.make(Txt.UI.SETUP_START, KitButton.Variant.PRIMARY, &"flag", "Entrée")
	start_button.custom_minimum_size = Vector2(250, 50)
	start_button.pressed.connect(start_race)
	row.add_child(start_button)
	return bar


func _check(text: String, on: bool, cb: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = on
	c.toggled.connect(func(v: bool) -> void:
		cb.call(v)
		_refresh())
	return c


func _rebuild_rows() -> void:
	for c in _rows.get_children():
		c.queue_free()
	for i in model.seats.size():
		var row := SeatRow.new()
		row.setup(model, i)
		row.changed.connect(_refresh)
		row.remove_requested.connect(_on_remove)
		_rows.add_child(row)


## Re-reads the whole model into the widgets (cheap; called after any edit).
func _refresh() -> void:
	var info := _track()
	if info != null:
		preview.set_track(info.id)
		_track_info.text = Txt.UI.track_info(info.space_count, info.corner_count) + " · " + Txt.UI.setup_default_laps(info.default_laps)
	Ui.set_segment(_laps_row, model.laps - 1)
	var colors: Array[int] = []
	for s in model.seats:
		colors.append(int(s["color_index"]))
	preview.set_cars(colors)
	_seat_title.text = Txt.UI.setup_seat_count(model.seats.size(), SetupModel.MAX_SEATS).to_upper()
	_add_button.set_disabled_reason("" if model.seats.size() < SetupModel.MAX_SEATS else Txt.UI.SETUP_FULL)
	var gi := SetupModel.GARAGE_MODES.find(model.garage_mode)
	Ui.set_segment(_garage_row, gi)
	Ui.set_segment(_track_row, tracks.find(info))
	_regular.set_pressed_no_signal(model.pool_regular)
	_advanced.set_pressed_no_signal(model.pool_advanced)
	_garage_hint.text = [Txt.UI.SETUP_GARAGE_OFF_HINT, Txt.UI.GARAGE_DRAFT_HINT, Txt.UI.GARAGE_QUICK_HINT][gi]
	_pools.visible = model.garage_mode == "draft"
	for row in _rows.get_children():
		if row is SeatRow and not row.is_queued_for_deletion():
			(row as SeatRow).refresh()
	var error := model.validate()
	start_button.set_disabled_reason(error)
	if error != "":
		_set_status(error, &"warning", Look.WARNING)
	elif model.human_count() == 0:
		_set_status(Txt.UI.SETUP_NEED_HUMAN_HINT, &"bot", Look.TEXT_MUTED)
	else:
		_set_status(Txt.UI.setup_ready(model.human_count(), model.seats.size()), &"check", Look.SUCCESS)


func _set_status(text: String, icon_name: StringName, color: Color) -> void:
	_status.text = text
	_status.add_theme_color_override(&"font_color", color if color != Look.SUCCESS else Look.TEXT)
	_status_icon.texture = Icons.tex(icon_name, 22, color)


func _track() -> TrackInfo:
	for t in tracks:
		if t.id == model.track_id:
			return t
	return null


func _on_track(i: int) -> void:
	model.set_track(tracks[i].id, tracks[i].default_laps)
	_refresh()


func _on_add() -> void:
	if model.add_seat():
		_rebuild_rows()
		_refresh()
		var last := _rows.get_child(_rows.get_child_count() - 1) as SeatRow
		last.name_edit.grab_focus.call_deferred()


func _on_remove(i: int) -> void:
	if model.remove_seat(i):
		_rebuild_rows()
		_refresh()


## Validates, remembers the seats, starts the race and opens its screen.
func start_race() -> void:
	if model.validate() != "" or Router.is_busy():
		return
	if Session.has_save() and model.human_count() > 0:
		if not await KitModal.confirm(self, Txt.UI.REPLACE_SAVE_TITLE, Txt.UI.REPLACE_SAVE_BODY,
				Txt.UI.SETUP_START, Txt.UI.CANCEL, true):
			return
	Settings.last_seats = model.to_last_seats()
	if Session.has_match():
		Session.end_match()
	if not Session.start_local(model.build_config(), model.track_id, model.build_seats()):
		KitToast.show_on(self, Txt.reason(Session.last_error), &"danger", 4.0)
		return
	Router.go(Session.entry_route())
