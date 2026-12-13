extends "res://ui/screens/track_editor/inspector_base.gd"
## Décor inspector: ground theme, brush palette (Sélection, Arbre, Rocher,
## Gradins; keys 1–4; clicking the active brush again rolls a new shape),
## and the selection (count, delete).

const DecorSwatch := preload("res://ui/screens/track_editor/decor_swatch.gd")

var ground: OptionButton
var tiles: Array[KitButton] = []
var swatches: Array[Control] = []
var captions: Array[Label] = []
var reroll: KitButton
var selection_label: Label
var delete_button: KitButton
var count_label: Label


func _build() -> void:
	var g := W.section(self, Txt.Editor.GROUND_TITLE, &"eye")
	ground = OptionButton.new()
	for theme_id in TrackGround.THEMES:
		ground.add_item(Txt.Editor.ground_name(theme_id))
	ground.item_selected.connect(_on_ground)
	g.add_child(ground)
	var col := W.section(self, Txt.Editor.DECOR_TITLE, &"flag")
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation", 6)
	col.add_child(grid)
	for i in TrackEditorState.BRUSHES.size():
		var b := KitButton.make("", KitButton.Variant.SECONDARY)
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(66, 72)
		b.tooltip_text = "%s (%s)" % [Txt.Editor.BRUSHES[i], Txt.Editor.BRUSH_KEYS[i]]
		b.pressed.connect(pick_brush.bind(i))
		var sw := DecorSwatch.new()
		b.add_child(sw)
		var caption := Ui.label(Txt.Editor.BRUSHES[i], &"Caption")
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(caption)
		captions.append(caption)
		if i == 0:
			b.set_meta(&"never_lock", true)
		grid.add_child(b)
		tiles.append(b)
		swatches.append(sw)
	reroll = KitButton.make(Txt.Editor.NEW_LOOK, KitButton.Variant.GHOST, &"refresh")
	reroll.pressed.connect(func() -> void:
		st.roll_seed(st.brush)
		st.selection_changed.emit())
	col.add_child(reroll)
	selection_label = Ui.label("", &"Muted")
	col.add_child(selection_label)
	delete_button = KitButton.make(Txt.Editor.DELETE_DECOR, KitButton.Variant.DANGER, &"cross")
	delete_button.tooltip_text = Txt.Editor.DELETE_DECOR + " (Suppr)"
	delete_button.pressed.connect(func() -> void: tools.decor.delete_selected())
	col.add_child(delete_button)
	count_label = Ui.label("", &"Caption")
	col.add_child(count_label)


func _sync() -> void:
	ground.select(maxi(TrackGround.THEMES.find(TrackGround.normalize(ed.doc.ground_theme)), 0))
	for i in tiles.size():
		var brush := TrackEditorState.BRUSHES[i]
		tiles[i].set_pressed_no_signal(st.brush == brush)
		var v := KitButton.Variant.PRIMARY if st.brush == brush else KitButton.Variant.SECONDARY
		if tiles[i].variant != v:
			tiles[i].variant = v
		# Dark ink on the mustard of the active tile (the muted caption colour
		# would vanish there).
		if st.brush == brush:
			captions[i].add_theme_color_override(&"font_color", Look.INK)
		else:
			captions[i].remove_theme_color_override(&"font_color")
		swatches[i].call(&"show_brush", brush, st.place_seed(brush), ed.doc.style, ed.doc.ground_theme)
	reroll.visible = st.is_placing()
	selection_label.visible = not st.decor.is_empty()
	selection_label.text = Txt.Editor.DECOR_SELECTED % st.decor.size()
	delete_button.visible = not st.decor.is_empty()
	count_label.text = Txt.Editor.DECOR_COUNT % ed.doc.decorations.size()


func _on_ground(i: int) -> void:
	if edit():
		ed.doc.ground_theme = TrackGround.THEMES[i]
		ed.notify(TrackEditorDoc.STYLE)


## Selects brush [param i] (palette click, keys 1–4).
func pick_brush(i: int) -> void:
	var brush := TrackEditorState.BRUSHES[i]
	if brush != TrackEditorState.SELECT and ed.read_only:
		tools.warn(Txt.Editor.LOCKED)
	elif brush == st.brush and st.is_placing():
		st.roll_seed(brush)  # v1: clicking the active tool again draws a new shape
		st.selection_changed.emit()
	else:
		st.set_brush(brush)
	refresh()
