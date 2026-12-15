extends VBoxContainer
## Right side of the track manager: large live preview, name with its
## « Officiel » / « Perso » badge, stats, « Musique : <titre> », and the TrackValidator report
## (« À corriger » errors, « Conseil » warnings, or "ready to race").

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const TrackPreview := preload("res://ui/screens/common/track_preview.gd")
const Row := preload("res://ui/kit/track_picker_row.gd")

var preview: TrackPreview
var name_label: Label
var stats_label: Label
var music_label: Label
var issues_box: VBoxContainer
var _badges: HBoxContainer


func _init() -> void:
	add_theme_constant_override(&"separation", 10)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview = TrackPreview.new()
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.custom_minimum_size = Vector2(0, 220)
	add_child(preview)
	var top := Ui.hbox(10)
	name_label = Ui.label("", &"Heading", Look.FS_XL)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.clip_text = true
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	_badges = Ui.hbox(6)
	_badges.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_badges)
	add_child(top)
	stats_label = Ui.label("", &"Muted", Look.FS_M)
	add_child(stats_label)
	music_label = Ui.label("", &"Muted", Look.FS_M)
	add_child(music_label)
	var status_panel := Ui.panel(&"Inset", 10)
	add_child(status_panel)
	var col := Ui.vbox(4)
	status_panel.add_child(col)
	col.add_child(Ui.section_title(Txt.Tracks.MANAGER_STATUS_TITLE, &"check"))
	issues_box = Ui.vbox(4)
	col.add_child(issues_box)


## Shows [param info] (null: nothing selected).
func show_info(info: TrackInfo) -> void:
	for c in _badges.get_children():
		_badges.remove_child(c)
		c.queue_free()
	for c in issues_box.get_children():
		issues_box.remove_child(c)
		c.queue_free()
	if info == null:
		preview.set_model(null)
		name_label.text = ""
		stats_label.text = Txt.Tracks.MANAGER_NONE_SELECTED
		music_label.text = ""
		return
	preview.set_track(info.id)
	name_label.text = info.name
	name_label.tooltip_text = info.name
	if not info.playable:
		_badges.add_child(Row.badge_chip(Txt.Tracks.UNPLAYABLE_BADGE, Look.WARNING, &"warning"))
	var chip := Row.kind_chip(info.is_builtin)
	chip.tooltip_text = Txt.Tracks.kind_tooltip(info.is_builtin)
	chip.mouse_filter = Control.MOUSE_FILTER_PASS
	_badges.add_child(chip)
	stats_label.text = Txt.Tracks.stats_line(info.space_count, info.corner_count, info.default_laps)
	music_label.text = Txt.Music.detail_line(info.music)
	var summary := Txt.Tracks.issue_summary(info.issues)
	if summary != "":
		stats_label.text += "  ·  " + summary
	if info.issues.is_empty():
		issues_box.add_child(_issue_line(Txt.Tracks.MANAGER_STATUS_OK, &"check", Look.SUCCESS))
		return
	for entry in info.issues:
		var is_error := str(entry.get("severity", "")) == "error"
		issues_box.add_child(_issue_line("%s : %s" % [Txt.Tracks.severity(entry), Txt.Tracks.issue(entry)],
				&"cross" if is_error else &"warning", Look.DANGER if is_error else Look.WARNING))


func _issue_line(text: String, icon_name: StringName, color: Color) -> Control:
	var row := Ui.hbox(8)
	row.add_child(Ui.icon(icon_name, 18, color))
	var l := Ui.label(text, &"", Look.FS_S)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	return row
