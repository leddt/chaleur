extends VBoxContainer
## « La course » panel of the lobby room: the chosen track (name, kind
## badge, stats; « Changer » opens the picker for the host), its live
## preview, laps and Garage mode (host edits, clients read the summary).
## Player tracks of the host are previewed from the lobby view, so clients
## never need the file.

signal race_changed(track_id: String, laps: int, garage_mode: String)

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const Logic := preload("res://ui/screens/online/lobby_logic.gd")
const TrackPreview := preload("res://ui/screens/common/track_preview.gd")
const TrackField := preload("res://ui/screens/common/track_picker_field.gd")

var is_host := false
var view: Dictionary = {}
var track_field: TrackField
var preview: TrackPreview
var summary: Label
var _laps_row: HBoxContainer
var _garage_row: HBoxContainer


func build(host: bool) -> void:
	is_host = host
	var panel := Ui.titled_panel(Txt.Net.RACE_TITLE, &"flag")
	add_child(panel)
	var col: VBoxContainer = panel.get_child(0)
	track_field = TrackField.new()
	track_field.allow_create = false
	track_field.set_editable(is_host)
	track_field.track_picked.connect(_on_track_picked)
	col.add_child(track_field)
	preview = TrackPreview.new()
	preview.custom_minimum_size = Vector2(0, 150 if is_host else 190)
	col.add_child(preview)
	summary = Ui.label("", &"", Look.FS_M)
	col.add_child(summary)
	if not is_host:
		return
	summary.visible = false
	var row := Ui.hbox(10)
	var laps_label := Ui.label(Txt.UI.SETUP_LAPS, &"", Look.FS_M)
	laps_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(laps_label)
	_laps_row = Ui.segmented(["1", "2", "3"], 1, func(i: int) -> void:
		race_changed.emit(_track_id(), i + 1, _mode()))
	_laps_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_laps_row)
	col.add_child(row)
	_garage_row = Ui.segmented([Txt.UI.GARAGE_OFF, Txt.UI.GARAGE_DRAFT, Txt.UI.GARAGE_QUICK], 0, func(i: int) -> void:
		race_changed.emit(_track_id(), Logic.laps_of(view), Logic.GARAGE_MODES[i]))
	col.add_child(_garage_row)


## Re-reads the lobby view; [param track] = Net.lobby_track() (null: no preview).
func refresh(p_view: Dictionary, track: TrackModel) -> void:
	view = p_view
	var laps := Logic.laps_of(view)
	var mode := _mode()
	preview.set_model(track)
	var shown := Logic.track_display(view, track, laps)
	track_field.show_track(str(shown["id"]), str(shown["name"]), bool(shown["builtin"]), str(shown["stats"]))
	summary.text = Txt.Net.race_summary(str(shown["name"]), laps, Logic.garage_name(mode))
	if is_host:
		Ui.set_segment(_laps_row, laps - 1)
		Ui.set_segment(_garage_row, Logic.GARAGE_MODES.find(mode))


## Host: a track from the picker dialog, at its default laps.
func _on_track_picked(track_id: String) -> void:
	var info := TrackLibrary.info(track_id)
	if info != null:
		race_changed.emit(info.id, clampi(info.default_laps, 1, 3), _mode())


func _track_id() -> String:
	return str(view.get("track_id", ""))


func _mode() -> String:
	return Logic.garage_mode(view.get("garage", {}))
