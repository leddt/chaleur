extends Button
## One track in a TrackPicker: thumbnail, name, kind badge (« Officiel » /
## « Perso »), « Incomplet » when unplayable, and the stats line. A focusable
## toggle button: Entrée / double click emit [signal activated].

signal activated(track_id: String)

const HEIGHT := 74.0

var info: TrackInfo
var thumb: TrackThumb
var _name: Label
var _stats: Label


func _init() -> void:
	toggle_mode = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(0, HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	theme_type_variation = &"GhostButton"
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 8
	row.offset_right = -10
	row.add_theme_constant_override(&"separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	thumb = TrackThumb.new()
	thumb.custom_minimum_size = Vector2(84, 62)
	thumb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(thumb)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override(&"separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)
	_name = Label.new()
	_name.theme_type_variation = &"Heading"
	_name.add_theme_font_size_override(&"font_size", Look.FS_M)
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name.clip_text = true
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_name)
	_stats = Label.new()
	_stats.theme_type_variation = &"Muted"
	_stats.add_theme_font_size_override(&"font_size", Look.FS_S)
	col.add_child(_stats)
	set_meta(&"top", top)


func setup(p_info: TrackInfo) -> void:
	info = p_info
	_name.text = info.name
	_stats.text = Txt.Tracks.stats_line(info.space_count, info.corner_count, info.default_laps)
	var top: HBoxContainer = get_meta(&"top")
	if not info.playable:
		top.add_child(badge_chip(Txt.Tracks.UNPLAYABLE_BADGE, Look.WARNING, &"warning"))
	top.add_child(kind_chip(info.is_builtin))
	thumb.set_info(info)
	tooltip_text = "%s\n%s" % [info.name, Txt.Tracks.kind_tooltip(info.is_builtin)]
	if not info.playable:
		tooltip_text += "\n" + Txt.Tracks.UNPLAYABLE_TOOLTIP


## « Officiel » (mustard, flag) / « Perso » (blue, person) chip.
static func kind_chip(is_builtin: bool) -> PanelContainer:
	return badge_chip(Txt.Tracks.kind_badge(is_builtin), Look.MUSTARD if is_builtin else Look.FUEL_BLUE,
			&"flag" if is_builtin else &"human")


static func badge_chip(caption: String, color: Color, icon_name: StringName) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(Look.RADIUS_S)
	sb.content_margin_left = 6
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override(&"panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(row)
	var ink := Look.text_on(color)
	var icon_rect := TextureRect.new()
	icon_rect.texture = Icons.tex(icon_name, 14, ink)
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon_rect)
	var l := Label.new()
	l.text = caption.to_upper()
	l.add_theme_font_size_override(&"font_size", Look.FS_XS)
	l.add_theme_color_override(&"font_color", ink)
	row.add_child(l)
	return p


func _make_custom_tooltip(for_text: String) -> Object:
	return KitTooltip.build(for_text, &"flag" if info != null and info.is_builtin else &"human")


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.double_click and mb.button_index == MOUSE_BUTTON_LEFT and info != null:
		activated.emit(info.id)
		accept_event()
	elif event.is_action_pressed(&"ui_accept") and info != null and button_pressed:
		activated.emit(info.id)
		accept_event()


## Group header of the picker list: icon and "MES CIRCUITS · 3".
static func group_header(builtin: bool, count: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	var top_gap := 4 if builtin else 12
	row.custom_minimum_size = Vector2(0, 22 + top_gap)
	var icon_rect := TextureRect.new()
	icon_rect.texture = Icons.tex(&"flag" if builtin else &"human", 16, Look.MUSTARD if builtin else Look.FUEL_BLUE)
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon_rect.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(icon_rect)
	var l := Label.new()
	l.theme_type_variation = &"Eyebrow"
	l.text = Txt.Tracks.group_header(builtin, count).to_upper()
	l.size_flags_vertical = Control.SIZE_SHRINK_END
	l.tooltip_text = Txt.Tracks.kind_tooltip(builtin)
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(l)
	return row
