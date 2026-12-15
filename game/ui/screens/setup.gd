extends "res://ui/screens/common/screen_base.gd"
## "Course locale" setup (DESIGN §7, §17): the same frame as the online lobby
## (setup_layout.gd): CIRCUIT (any built-in or player track through the
## TrackPickerDialog, live preview, laps) and MODULE GARAGE on the left, the
## driver table (1–6 seats) and the footer (seed behind « Options
## avancées ») on the right. Validates through SetupModel, remembers the
## seats in Settings.last_seats, then Session.start_local → entry route.
## Route params: {"track_id": id} preselects a playable track.

const SetupModel := preload("res://ui/screens/common/setup_model.gd")
const Layout := preload("res://ui/screens/common/setup_layout.gd")
const CircuitPanel := preload("res://ui/screens/common/circuit_panel.gd")
const CoursePanel := preload("res://ui/screens/common/course_panel.gd")
const DriverTable := preload("res://ui/screens/common/driver_table.gd")
const SetupFooter := preload("res://ui/screens/common/setup_footer.gd")
const TrackPreview := preload("res://ui/screens/common/track_preview.gd")
const TrackField := preload("res://ui/screens/common/track_picker_field.gd")

var model := SetupModel.new()
var tracks: Array[TrackInfo] = []
var circuit: CircuitPanel
var course: CoursePanel
var table: DriverTable
var footer: SetupFooter
var start_button: KitButton
var seed_edit: LineEdit
## Shortcuts into the CIRCUIT panel.
var preview: TrackPreview
var track_field: TrackField


func _build() -> void:
	set_header(Txt.UI.SETUP_TITLE, Txt.UI.SETUP_EYEBROW)
	music_context = &"lobby"
	tracks = TrackLibrary.list(true)
	model.load_seats(Settings.last_seats)
	var asked := str(route_params().get("track_id", ""))
	var wanted := TrackLibrary.info(asked)
	if wanted != null and wanted.playable:
		model.set_track(wanted.id, wanted.default_laps)
	elif not tracks.is_empty():
		model.set_track(tracks[0].id, tracks[0].default_laps)
	if asked != "" and (wanted == null or not wanted.playable):
		# Asked for a draft or a deleted track: say why another one is shown.
		KitToast.show_on.call_deferred(self, Txt.Tracks.error("not_found" if wanted == null else "track_unplayable"),
				&"warning", 4.0)
	var cols := Layout.columns(body)
	circuit = CircuitPanel.new()
	circuit.build(true, true)
	circuit.track_picked.connect(choose_track)
	circuit.create_requested.connect(_on_create_track)
	circuit.laps_picked.connect(func(laps: int) -> void:
		model.laps = laps
		_refresh())
	cols[0].add_child(circuit)
	preview = circuit.preview
	track_field = circuit.track_field
	course = CoursePanel.new()
	course.build(true)
	course.changed.connect(_on_course)
	cols[0].add_child(course)
	table = DriverTable.new()
	table.build(["human", "bot"] as Array[String], false, true)
	_connect_table()
	start_button = KitButton.make(Txt.UI.SETUP_START, KitButton.Variant.PRIMARY, &"flag", "Entrée")
	start_button.pressed.connect(start_race)
	footer = SetupFooter.new()
	footer.build(start_button, KitButton.make(Txt.UI.SETUP_ADVANCED, KitButton.Variant.GHOST, &"settings"))
	footer.secondary.tooltip_text = Txt.UI.SETUP_SEED_HINT
	footer.add_seed(model.seed_text, func(t: String) -> void:
		model.seed_text = t
		_refresh())
	seed_edit = footer.seed_edit
	cols[1].add_child(Layout.drivers_panel(table, footer))
	_refresh()


func _entered() -> void:
	start_button.grab_focus()


func _connect_table() -> void:
	table.name_edited.connect(func(i: int, t: String) -> void: _edit(i, "name", t))
	table.level_picked.connect(func(i: int, v: int) -> void: _edit(i, "bot_level", v))
	table.handicap_picked.connect(func(i: int, v: int) -> void: _edit(i, "handicap", v))
	table.color_pressed.connect(func(i: int) -> void:
		model.cycle_color(i)
		_refresh())
	table.kind_pressed.connect(func(i: int) -> void:
		_edit(i, "kind", "human" if str(model.seats[i]["kind"]) == "bot" else "bot"))
	table.remove_pressed.connect(func(i: int) -> void:
		if model.remove_seat(i):
			_refresh())
	table.add_pressed.connect(add_seat)


func _edit(i: int, key: String, value: Variant) -> void:
	model.set_seat(i, key, value)
	_refresh()


## Re-reads the whole model into the widgets (cheap; called after any edit).
func _refresh() -> void:
	var info := _track()
	circuit.show_info(info, model.laps)
	circuit.set_laps(model.laps)
	var colors: Array[int] = []
	for s in model.seats:
		colors.append(int(s["color_index"]))
	circuit.set_cars(colors)
	course.show_state(model.garage_mode, model.pool_regular, model.pool_advanced)
	table.show_rows(model.rows(), "" if model.seats.size() < SetupModel.MAX_SEATS else Txt.UI.SETUP_FULL)
	var error := model.validate()
	start_button.set_disabled_reason(error)
	if error != "":
		footer.set_status(error, &"warning", Look.WARNING)
	elif model.human_count() == 0:
		footer.set_status(Txt.UI.SETUP_NEED_HUMAN_HINT, &"bot", Look.TEXT_MUTED)
	else:
		footer.set_status(Txt.UI.setup_ready(model.human_count(), model.seats.size()), &"check", Look.SUCCESS)


func _track() -> TrackInfo:
	return TrackLibrary.info(model.track_id) if model.track_id != "" else null


## A track picked in the dialog (any playable built-in or player track).
func choose_track(track_id: String) -> bool:
	var info := TrackLibrary.info(track_id)
	if info == null or not info.playable:
		return false
	model.set_track(info.id, info.default_laps)
	_refresh()
	return true


## Empty « Mes circuits » in the dialog: open the editor (else the manager).
func _on_create_track() -> void:
	if Router.can_go(&"track_editor"):
		Router.go(&"track_editor", {"new": true})
	else:
		Router.go(&"tracks")


func _on_course(mode: String, regular: bool, advanced: bool) -> void:
	model.garage_mode = mode
	model.pool_regular = regular
	model.pool_advanced = advanced
	_refresh()


## « Ajouter » [param kind] ("human" | "bot"), then focus its name.
func add_seat(kind: String = "") -> void:
	if model.add_seat(kind):
		_refresh()
		var last := table.row(table.row_count() - 1)
		last.name_edit.grab_focus.call_deferred()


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
	ScreenMusic.prefetch(ScreenMusic.race_song())  # loads during the screen change
	Router.go(Session.entry_route())
