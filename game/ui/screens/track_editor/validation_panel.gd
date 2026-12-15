extends PanelContainer
## Live check of the edited track (TrackValidator issues + name): errors
## first ("À corriger", they block saving), then advice ("Conseil").

const Ui := preload("res://ui/screens/common/ui_bits.gd")

var _list: VBoxContainer
var _title: Label
var _icon: TextureRect


func _init() -> void:
	theme_type_variation = &"Inset"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := Ui.vbox(6)
	add_child(col)
	var head := Ui.hbox(8)
	_icon = Ui.icon(&"check", 18, Look.SUCCESS)
	head.add_child(_icon)
	_title = Ui.label(Txt.Editor.CHECK_TITLE.to_upper(), &"Eyebrow")
	head.add_child(_title)
	col.add_child(head)
	_list = Ui.vbox(4)
	col.add_child(_list)
	show_issues([])


## Lists [param issues] ({key, severity, detail}).
func show_issues(issues: Array[Dictionary]) -> void:
	for child in _list.get_children():
		child.queue_free()
	_icon.texture = Icons.tex(
		&"warning" if not issues.is_empty() else &"check", 18,
		Look.DANGER if has_errors(issues) else (Look.WARNING if not issues.is_empty() else Look.SUCCESS))
	if issues.is_empty():
		_list.add_child(Ui.label(Txt.Editor.CHECK_OK, &"", Look.FS_S, Look.SUCCESS))
		return
	var ordered := issues.filter(func(i: Dictionary) -> bool: return i.get("severity") == TrackValidator.ERROR)
	ordered.append_array(issues.filter(func(i: Dictionary) -> bool: return i.get("severity") != TrackValidator.ERROR))
	for issue: Dictionary in ordered:
		var err: bool = issue.get("severity") == TrackValidator.ERROR
		var row := Ui.hbox(6)
		var ic := Ui.icon(&"cross" if err else &"info", 16, Look.DANGER if err else Look.WARNING)
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(ic)
		var l := Ui.label(issue_text(issue), &"", Look.FS_S, Look.TEXT if err else Look.TEXT_MUTED)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size = Vector2(200, 0)
		l.tooltip_text = Txt.Tracks.severity(issue)
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(l)
		_list.add_child(row)


static func has_errors(issues: Array[Dictionary]) -> bool:
	return TrackValidator.has_errors(issues)


## French sentence of an issue (validator keys, or library name errors).
static func issue_text(issue: Dictionary) -> String:
	var key := str(issue.get("key", ""))
	if key in TrackValidator.KEYS:
		return Txt.Tracks.issue(issue)
	return Txt.Tracks.error(key)


## First error sentence ("" when the track can be saved).
static func first_error(issues: Array[Dictionary]) -> String:
	for issue in issues:
		if issue.get("severity") == TrackValidator.ERROR:
			return issue_text(issue)
	return ""
