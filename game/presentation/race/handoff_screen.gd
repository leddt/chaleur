extends Control
## Hot-seat handoff before a secret plan (≥ 2 local humans, DESIGN §5.2):
## hides the previous hand behind a full-screen veil, says whose turn it is
## to plan and why, and offers "a previous player wants to change their plan".

signal accepted
signal edit_requested(player: int)

const R := preload("res://ui/text/txt_race.gd")

var _edit_box: VBoxContainer


## Builds the screen for [param player_name] / [param color]. [param recap]:
## a line about the round. [param editable]: [[player, name]] who may unplan.
func setup(player_name: String, color: Color, recap: String, editable: Array) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := KitBackdrop.new()
	add_child(bg)
	var tint := ColorRect.new()
	tint.color = Color(color, 0.08)
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tint)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"ModalPanel"
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 14)
	panel.add_child(col)
	var eyebrow := Label.new()
	eyebrow.theme_type_variation = &"Eyebrow"
	eyebrow.text = recap.to_upper()
	col.add_child(eyebrow)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 12)
	col.add_child(head)
	var chip := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(Look.RADIUS_M)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	chip.add_theme_stylebox_override(&"panel", sb)
	var car := TextureRect.new()
	car.texture = Icons.tex(&"car", 36, Palette.text_on(color))
	chip.add_child(car)
	head.add_child(chip)
	var title := Label.new()
	title.theme_type_variation = &"Title"
	title.add_theme_font_size_override(&"font_size", Look.FS_XL)
	title.text = R.handoff_plan_title(player_name)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(440, 0)
	head.add_child(title)
	var body := Label.new()
	body.text = Txt.UI.HANDOFF_BODY
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_color_override(&"font_color", Look.TEXT_MUTED)
	col.add_child(body)
	var go := KitButton.make(Txt.UI.handoff_button(player_name), KitButton.Variant.PRIMARY, &"eye", "Entrée")
	go.pressed.connect(func() -> void: accepted.emit())
	col.add_child(go)
	go.ready.connect(go.grab_focus)
	_edit_box = VBoxContainer.new()
	col.add_child(_edit_box)
	for entry: Variant in editable:
		var who: Array = entry
		var b := KitButton.make(R.handoff_edit(str(who[1])), KitButton.Variant.GHOST, &"arrow_left")
		var p := int(who[0])
		b.pressed.connect(func() -> void: edit_requested.emit(p))
		_edit_box.add_child(b)
	if not Engine.is_editor_hint():
		modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(self, ^"modulate:a", 1.0, Look.T_MED)
