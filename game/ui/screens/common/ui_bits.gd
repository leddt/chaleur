extends RefCounted
## Small layout helpers shared by the screens (labels, panels, segmented
## choices). Everything is themed through Look's type variations.


static func label(text: String, variation: StringName = &"", font_size: int = 0, color: Variant = null) -> Label:
	var l := Label.new()
	l.text = text
	if variation != &"":
		l.theme_type_variation = variation
	if font_size > 0:
		l.add_theme_font_size_override(&"font_size", font_size)
	if color is Color:
		l.add_theme_color_override(&"font_color", color)
	return l


## Muted wrapping paragraph.
static func hint(text: String, min_width: float = 0.0) -> Label:
	var l := label(text, &"Muted")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(min_width, 0)
	return l


static func panel(variation: StringName = &"", padding: int = -1) -> PanelContainer:
	var p := PanelContainer.new()
	if variation != &"":
		p.theme_type_variation = variation
	if padding >= 0:
		var sb := p.get_theme_stylebox(&"panel", variation).duplicate() as StyleBox
		if sb != null:
			sb.content_margin_left = padding
			sb.content_margin_right = padding
			sb.content_margin_top = padding
			sb.content_margin_bottom = padding
			p.add_theme_stylebox_override(&"panel", sb)
	return p


static func vbox(separation: int = 8) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override(&"separation", separation)
	return b


static func hbox(separation: int = 8) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override(&"separation", separation)
	return b


static func spacer(expand_h: bool = true) -> Control:
	var c := Control.new()
	if expand_h:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func icon(name: StringName, px: int = 22, color: Color = Look.TEXT) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Icons.tex(name, px, color)
	t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Eyebrow caption + optional icon, used as a section title inside panels.
static func section_title(text: String, icon_name: StringName = &"", accent: Color = Look.MUSTARD) -> HBoxContainer:
	var row := hbox(8)
	if icon_name != &"":
		row.add_child(icon(icon_name, 18, accent))
	var l := label(text.to_upper(), &"Eyebrow")
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	return row


## Segmented choice: one toggle KitButton per label in a shared group.
## [param on_pick] receives the index. Returns the row (buttons are its children).
static func segmented(labels: Array, selected: int, on_pick: Callable, icons: Array = []) -> HBoxContainer:
	var row := hbox(6)
	var group := ButtonGroup.new()
	for i in labels.size():
		var b := KitButton.make(str(labels[i]), KitButton.Variant.SECONDARY,
				icons[i] if i < icons.size() else &"")
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == selected
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggled.connect(func(on: bool) -> void:
			if on:
				on_pick.call(i))
		row.add_child(b)
	_style_segmented(row)
	return row


## Selects index [param i] of a [method segmented] row without emitting.
static func set_segment(row: HBoxContainer, i: int) -> void:
	for j in row.get_child_count():
		var b := row.get_child(j) as BaseButton
		b.set_pressed_no_signal(j == i)


static func _style_segmented(row: HBoxContainer) -> void:
	for child in row.get_children():
		var b := child as KitButton
		# KitButton resets its stylebox overrides in _ready: style it afterwards.
		b.ready.connect(_style_selected.bind(b), CONNECT_ONE_SHOT)


static func _style_selected(b: KitButton) -> void:
	var pressed := b.get_theme_stylebox(&"normal", &"PrimaryButton")
	var hover := b.get_theme_stylebox(&"hover", &"PrimaryButton")
	var ink := b.get_theme_color(&"font_color", &"PrimaryButton")
	if pressed == null:
		return
	b.add_theme_stylebox_override(&"pressed", pressed)
	b.add_theme_stylebox_override(&"hover_pressed", hover if hover != null else pressed)
	for key: StringName in [&"font_pressed_color", &"font_hover_pressed_color"]:
		b.add_theme_color_override(key, ink)
	b.add_theme_color_override(&"icon_pressed_color", ink)
	b.add_theme_color_override(&"icon_hover_pressed_color", ink)


## Small rounded chip in a seat colour (name tag).
static func color_chip(text: String, color: Color, font_size: int = Look.FS_S) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(Look.RADIUS_S)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override(&"panel", sb)
	var l := label(text, &"", font_size, Palette.text_on(color))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


## Display name of a track id (the id itself if unknown).
static func track_name(track_id: String) -> String:
	var info := TrackLibrary.info(track_id)
	return info.name if info != null else track_id


## Saves the window's current frame to [param path] (PNG) after rendering.
static func screenshot(node: Node, path: String) -> void:
	await RenderingServer.frame_post_draw
	var image := node.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	image.save_png(path)


## Card panel holding a VBox (child 0) that starts with a section title.
static func titled_panel(title: String, icon_name: StringName, padding: int = 18, separation: int = 10) -> PanelContainer:
	var p := panel(&"", padding)
	var col := vbox(separation)
	p.add_child(col)
	col.add_child(section_title(title, icon_name))
	return p


## Read-only [method segmented] row (lobby client): the buttons ignore the
## mouse and the keyboard, the unselected ones are dimmed.
static func set_segment_readonly(row: HBoxContainer, readonly: bool) -> void:
	for child in row.get_children():
		var b := child as BaseButton
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE if readonly else Control.MOUSE_FILTER_STOP
		b.focus_mode = Control.FOCUS_NONE if readonly else Control.FOCUS_ALL
		b.modulate.a = 0.45 if readonly and not b.button_pressed else 1.0


## Thin horizontal rule (separates sections inside one panel: no nested card).
static func divider() -> ColorRect:
	var r := ColorRect.new()
	r.color = Look.LINE_SOFT
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
