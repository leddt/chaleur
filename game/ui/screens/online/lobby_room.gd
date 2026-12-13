extends HBoxContainer
## The lobby itself (host and clients): invitation (share code or addresses,
## "Copier"), race options (host edits, clients read), the seat list and the
## footer ("Lancer" with the reason when disabled, or the "Prêt" toggle).
## Widgets only: lobby.gd turns the signals into Net calls.

signal start_pressed
signal ready_toggled(on: bool)
signal leave_pressed
signal seats_requested(seats: Array[SeatInfo])
signal race_changed(track_id: String, laps: int, garage_mode: String)
signal kick_requested(index: int)
signal copied(text: String)

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const Logic := preload("res://ui/screens/online/lobby_logic.gd")
const SeatRow := preload("res://ui/screens/online/lobby_seat_row.gd")
const TrackPreview := preload("res://ui/screens/common/track_preview.gd")

var is_host := false
var view: Dictionary = {}
var me := -1
var tracks: Array[TrackInfo] = []
var code_label: Label
var share_lines: Label
var copy_button: KitButton
var start_button: KitButton
var ready_button: KitButton
var status_label: Label
var preview: TrackPreview
var rows: VBoxContainer
var add_bot: KitButton
var add_remote: KitButton
var _share_hint: Label
var _share_value := ""
var _summary: Label
var _track_row: HBoxContainer
var _laps_row: HBoxContainer
var _garage_row: HBoxContainer
var _status_icon: TextureRect


func _init() -> void:
	add_theme_constant_override(&"separation", 20)
	tracks = TrackLibrary.list()


## Builds the widgets for a host or a client (once).
func build(host: bool) -> void:
	is_host = host
	var left := Ui.vbox(14)
	left.custom_minimum_size = Vector2(420, 0)
	add_child(left)
	left.add_child(_share_panel())
	left.add_child(_race_panel())
	var right := Ui.vbox(14)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(right)
	right.add_child(_seats_panel())
	right.add_child(Ui.spacer(false))
	right.add_child(_footer())


## Re-reads a lobby view (Net.lobby()) and the share hints.
func refresh(p_view: Dictionary, p_me: int, hints: Dictionary, status_text: String) -> void:
	view = p_view
	me = p_me
	_refresh_share(hints, status_text)
	_refresh_race()
	var seats: Array = view.get("seats", [])
	while rows.get_child_count() < seats.size():
		var row := SeatRow.new()
		row.level_pressed.connect(func(i: int) -> void: _request(Logic.with_next_level(view, i)))
		row.remove_pressed.connect(func(i: int) -> void: _request(Logic.without(view, i)))
		row.kick_pressed.connect(func(i: int) -> void: kick_requested.emit(i))
		rows.add_child(row)
	while rows.get_child_count() > seats.size():
		var last := rows.get_child(rows.get_child_count() - 1)
		rows.remove_child(last)
		last.queue_free()
	var colors: Array[int] = []
	for i in seats.size():
		var s: Dictionary = seats[i]
		(rows.get_child(i) as SeatRow).show_seat(i, s, me, is_host)
		if not bool(s.get("open", false)):
			colors.append(int(s.get("color_index", 0)))
	preview.set_cars(colors)
	var full := "" if seats.size() < Logic.MAX_SEATS else Txt.Net.ADD_FULL
	if is_host:
		add_bot.set_disabled_reason(full)
		add_remote.set_disabled_reason(full)
	_refresh_footer()


func _refresh_share(hints: Dictionary, status_text: String) -> void:
	var code := str(hints.get("code", ""))
	if not is_host:
		code_label.text = status_text
		share_lines.text = Txt.Net.WAIT_HOST
		copy_button.visible = false
		return
	var full := not _has_open_seat()
	code_label.add_theme_font_size_override(&"font_size", Look.FS_XL if code != "" and not full else Look.FS_L)
	var public := str(hints.get("public", ""))
	var lan: Array = hints.get("lan", [])
	if code != "":
		code_label.text = code
		share_lines.text = Txt.Net.HINT_CODE.format({"code": code}) if full else ""
		_share_hint.text = Txt.Net.SHARE_CODE_HINT
		_share_value = code
	else:
		var lines := Txt.Net.share_lines(hints)
		if not status_text in ["", Txt.Net.status("hosting")]:
			lines = PackedStringArray([status_text])  # relay lost: the code is gone
		_share_value = public if public != "" else (str(lan[0]) if not lan.is_empty() else "")
		code_label.text = _share_value if _share_value != "" else Txt.Net.ROOM_OPEN
		share_lines.text = "\n".join(lines)
		_share_hint.text = Txt.Net.SHARE_DIRECT_HINT
	if full:
		code_label.text = Txt.Net.ROOM_FULL
	code_label.tooltip_text = _share_value
	copy_button.visible = _share_value != ""


## A remote seat still waits for a player.
func _has_open_seat() -> bool:
	for s: Dictionary in view.get("seats", []):
		if bool(s.get("open", false)):
			return true
	return false


func _refresh_race() -> void:
	var track_id := str(view.get("track_id", ""))
	var laps := Logic.laps_of(view)
	var mode := Logic.garage_mode(view.get("garage", {}))
	preview.set_track(track_id)
	_summary.text = Txt.Net.race_summary(Ui.track_name(track_id), laps, Logic.garage_name(mode))
	if is_host:
		Ui.set_segment(_track_row, tracks.map(func(t: TrackInfo) -> String: return t.id).find(track_id))
		Ui.set_segment(_laps_row, laps - 1)
		Ui.set_segment(_garage_row, Logic.GARAGE_MODES.find(mode))


func _refresh_footer() -> void:
	if is_host:
		var why := Logic.start_blocker(view)
		start_button.set_disabled_reason(why)
		_set_status(why if why != "" else Txt.Net.ALL_READY, &"warning" if why != "" else &"check",
				Look.WARNING if why != "" else Look.SUCCESS)
		return
	var seats: Array = view.get("seats", [])
	var is_ready := me >= 0 and me < seats.size() and bool((seats[me] as Dictionary).get("ready", false))
	ready_button.set_pressed_no_signal(is_ready)
	ready_button.text = Txt.Net.READY_ON if not is_ready else Txt.Net.READY_OFF
	ready_button.icon_name = &"check" if not is_ready else &"cross"
	if is_ready:
		_set_status(Txt.Net.CLIENT_READY, &"check", Look.SUCCESS)
	else:
		_set_status(Txt.Net.CLIENT_NOT_READY, &"info", Look.TEXT_MUTED)


func _set_status(text: String, icon_name: StringName, color: Color) -> void:
	status_label.text = text
	status_label.add_theme_color_override(&"font_color", color if color != Look.SUCCESS else Look.TEXT)
	_status_icon.texture = Icons.tex(icon_name, 22, color)


func _request(seats: Array[SeatInfo]) -> void:
	if not seats.is_empty():
		seats_requested.emit(seats)


func _share_panel() -> Control:
	var panel := Ui.titled_panel(Txt.Net.SHARE_TITLE if is_host else Txt.Net.CLIENT_PANEL, &"network")
	var col: VBoxContainer = panel.get_child(0)
	var row := Ui.hbox(10)
	code_label = Ui.label("", &"Title", Look.FS_XL if is_host else Look.FS_L)
	code_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	code_label.clip_text = true
	row.add_child(code_label)
	copy_button = KitButton.make(Txt.Net.COPY, KitButton.Variant.SECONDARY, &"deck", "C")
	copy_button.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(_share_value)
		copied.emit(_share_value))
	row.add_child(copy_button)
	col.add_child(row)
	share_lines = Ui.label("", &"Muted", Look.FS_S)
	share_lines.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	share_lines.custom_minimum_size = Vector2(380, 0)
	col.add_child(share_lines)
	_share_hint = Ui.hint("", 380)
	_share_hint.visible = is_host
	col.add_child(_share_hint)
	return panel


func _race_panel() -> Control:
	var panel := Ui.titled_panel(Txt.Net.RACE_TITLE, &"flag")
	var col: VBoxContainer = panel.get_child(0)
	preview = TrackPreview.new()
	preview.custom_minimum_size = Vector2(0, 150 if is_host else 210)
	col.add_child(preview)
	_summary = Ui.label("", &"", Look.FS_M)
	col.add_child(_summary)
	if not is_host:
		return panel
	_summary.visible = false
	_track_row = Ui.segmented(tracks.map(func(t: TrackInfo) -> String: return t.name), 0, func(i: int) -> void:
		var t := tracks[i]
		race_changed.emit(t.id, clampi(t.default_laps, 1, 3), Logic.garage_mode(view.get("garage", {}))))
	col.add_child(_track_row)
	var row := Ui.hbox(10)
	var laps_label := Ui.label(Txt.UI.SETUP_LAPS, &"", Look.FS_M)
	laps_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(laps_label)
	_laps_row = Ui.segmented(["1", "2", "3"], 1, func(i: int) -> void:
		race_changed.emit(str(view.get("track_id", "")), i + 1, Logic.garage_mode(view.get("garage", {}))))
	_laps_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_laps_row)
	col.add_child(row)
	_garage_row = Ui.segmented([Txt.UI.GARAGE_OFF, Txt.UI.GARAGE_DRAFT, Txt.UI.GARAGE_QUICK], 0, func(i: int) -> void:
		race_changed.emit(str(view.get("track_id", "")), Logic.laps_of(view), Logic.GARAGE_MODES[i]))
	col.add_child(_garage_row)
	return panel


func _seats_panel() -> Control:
	var panel := Ui.titled_panel(Txt.Net.SEATS_TITLE, &"human")
	var col: VBoxContainer = panel.get_child(0)
	if is_host:
		var head: HBoxContainer = col.get_child(0)
		head.add_child(Ui.spacer())
		add_bot = KitButton.make(Txt.Net.ADD_BOT, KitButton.Variant.SECONDARY, &"plus")
		add_bot.pressed.connect(func() -> void: _request(Logic.with_bot(view)))
		head.add_child(add_bot)
		add_remote = KitButton.make(Txt.Net.ADD_REMOTE, KitButton.Variant.SECONDARY, &"network")
		add_remote.pressed.connect(func() -> void: _request(Logic.with_remote(view)))
		head.add_child(add_remote)
	rows = Ui.vbox(6)
	col.add_child(rows)
	return panel


func _footer() -> Control:
	var bar := Ui.panel(&"Raised", 12)
	var row := Ui.hbox(12)
	bar.add_child(row)
	_status_icon = Ui.icon(&"info", 22, Look.TEXT_MUTED)
	row.add_child(_status_icon)
	status_label = Ui.label("", &"", Look.FS_M)
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(status_label)
	var leave := KitButton.make(Txt.Net.LEAVE, KitButton.Variant.GHOST, &"arrow_left")
	leave.pressed.connect(func() -> void: leave_pressed.emit())
	row.add_child(leave)
	if is_host:
		start_button = KitButton.make(Txt.Net.START, KitButton.Variant.PRIMARY, &"flag", "Entrée")
		start_button.custom_minimum_size = Vector2(230, 50)
		start_button.pressed.connect(func() -> void: start_pressed.emit())
		row.add_child(start_button)
	else:
		ready_button = KitButton.make(Txt.Net.READY_ON, KitButton.Variant.PRIMARY, &"check", "Entrée")
		ready_button.toggle_mode = true
		ready_button.custom_minimum_size = Vector2(230, 50)
		ready_button.toggled.connect(func(on: bool) -> void: ready_toggled.emit(on))
		row.add_child(ready_button)
	return bar
