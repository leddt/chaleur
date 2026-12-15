extends PanelContainer
## « CIRCUIT » panel of the race preparation screens (local setup and online
## lobby, DESIGN §17): the chosen track (track_picker_field.gd: name, badge,
## stats, « Changer »), its live preview with the cars on the grid (fills
## the free height of the column), and the laps. Read-only for lobby clients.

signal track_picked(track_id: String)
signal create_requested
signal laps_picked(laps: int)

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const TrackPreview := preload("res://ui/screens/common/track_preview.gd")
const TrackField := preload("res://ui/screens/common/track_picker_field.gd")
const PANEL_PAD := 16
const PANEL_SEP := 10

var editable := true
var track_field: TrackField
var preview: TrackPreview
var _laps_row: HBoxContainer


## [param p_editable]: « Changer » and laps; [param allow_create]: « Créer
## un circuit » in the picker's empty state (local setup only).
func build(p_editable: bool, allow_create: bool) -> void:
	editable = p_editable
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sb := get_theme_stylebox(&"panel").duplicate() as StyleBox
	if sb != null:
		for side: Side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			sb.set_content_margin(side, PANEL_PAD)
		add_theme_stylebox_override(&"panel", sb)
	var col := Ui.vbox(PANEL_SEP)
	add_child(col)
	var title := Ui.section_title(Txt.UI.SETUP_TRACK, &"flag")
	col.add_child(title)
	track_field = TrackField.new()
	title.add_child(Ui.spacer())
	title.add_child(track_field.badge_slot)
	track_field.allow_create = allow_create
	track_field.set_editable(editable)
	track_field.track_picked.connect(func(id: String) -> void: track_picked.emit(id))
	track_field.create_requested.connect(func() -> void: create_requested.emit())
	col.add_child(track_field)
	preview = TrackPreview.new()
	preview.custom_minimum_size = Vector2(0, 110)
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# A picture, not a box in the box: flat well, no inset border.
	var well := StyleBoxFlat.new()
	well.bg_color = Look.SURFACE_LO
	well.set_corner_radius_all(Look.RADIUS_M)
	preview.add_theme_stylebox_override(&"panel", well)
	col.add_child(preview)
	var row := Ui.hbox(10)
	var laps_label := Ui.label(Txt.UI.SETUP_LAPS, &"", Look.FS_M)
	laps_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(laps_label)
	_laps_row = Ui.segmented(["1", "2", "3"], 1, func(i: int) -> void: laps_picked.emit(i + 1))
	_laps_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_laps_row)
	col.add_child(row)


## A library track ([param laps] for the stats line).
func show_info(info: TrackInfo, laps: int) -> void:
	track_field.show_info(info, laps)
	preview.set_track(info.id if info != null else "")


## Any track (lobby: the client may only have the host's document).
func show_track(id: String, track_name: String, builtin: bool, stats: String, model: TrackModel) -> void:
	track_field.show_track(id, track_name, builtin, stats)
	preview.set_model(model)


func set_laps(laps: int) -> void:
	Ui.set_segment(_laps_row, clampi(laps, 1, 3) - 1)
	Ui.set_segment_readonly(_laps_row, not editable)


## Cars on the grid, one colour index per seat (pole first).
func set_cars(color_indices: Array[int]) -> void:
	preview.set_cars(color_indices)
