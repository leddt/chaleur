extends RefCounted
## Static pieces of the editor screen: the official-track banner and the
## status bar (contextual hint + track summary).

const Ui := preload("res://ui/screens/common/ui_bits.gd")


## Warning strip; its Label is meta "label", its TextureRect meta "icon".
static func banner() -> PanelContainer:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Look.WARNING, 0.16)
	sb.border_color = Look.WARNING
	sb.border_width_left = 4
	sb.set_corner_radius_all(Look.RADIUS_S)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	panel.add_theme_stylebox_override(&"panel", sb)
	var row := Ui.hbox(10)
	panel.add_child(row)
	var icon := Ui.icon(&"lock", 20, Look.WARNING)
	row.add_child(icon)
	panel.set_meta(&"icon", icon)
	var label := Ui.label("", &"", Look.FS_M, Look.TEXT)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	panel.set_meta(&"label", label)
	return panel


## Banner of [param ed]: read-only built-in, built-in in developer mode, or
## unsaved copy; hidden otherwise.
static func show_banner(panel: PanelContainer, ed: TrackEditorDoc) -> void:
	var copy := ed.is_new() and ed.copy_of != ""
	panel.visible = ed.is_builtin() or copy
	var label: Label = panel.get_meta(&"label")
	var icon: TextureRect = panel.get_meta(&"icon")
	var sb := panel.get_theme_stylebox(&"panel") as StyleBoxFlat
	if sb != null:
		var tint := Look.INFO if copy else Look.WARNING
		sb.bg_color = Color(tint, 0.16)
		sb.border_color = tint
	if copy:
		label.text = Txt.Editor.COPY_UNSAVED
		icon.texture = Icons.tex(&"info", 20, Look.INFO)
	elif ed.read_only:
		label.text = Txt.Editor.BANNER_READ_ONLY
		icon.texture = Icons.tex(&"lock", 20, Look.WARNING)
	else:
		label.text = Txt.Editor.BANNER_BUILTIN % ed.track_id
		icon.texture = Icons.tex(&"warning", 20, Look.WARNING)


## Bottom line; Labels are metas "hint" and "summary".
static func status_bar() -> HBoxContainer:
	var bar := Ui.hbox(12)
	bar.add_child(Ui.icon(&"info", 16, Look.INFO))
	var hint := Ui.label("", &"Caption")
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hint.clip_text = true
	bar.add_child(hint)
	var summary := Ui.label("", &"Stat", Look.FS_S)
	bar.add_child(summary)
	bar.set_meta(&"hint", hint)
	bar.set_meta(&"summary", summary)
	return bar


## Status-bar hint key for the current mode and selection.
static func hint_key(ed: TrackEditorDoc, st: TrackEditorState) -> StringName:
	if ed.read_only:
		return &"read_only"
	match st.mode:
		TrackEditorState.Mode.TRACE:
			var auto := ed.doc.spline.get_point(st.point).type == TrackSpline.PointType.AUTO_SMOOTH
			return &"trace" if auto else &"trace_handles"
		TrackEditorState.Mode.SPACES:
			return &"spaces_selected" if st.space >= 0 else &"spaces"
		TrackEditorState.Mode.SECTORS:
			return &"sectors"
		TrackEditorState.Mode.DECOR:
			return &"decor_place" if st.is_placing() else &"decor_select"
	return Txt.Editor.MODE_HINT_KEYS[int(st.mode)]
