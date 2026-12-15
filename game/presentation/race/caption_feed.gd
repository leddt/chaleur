extends VBoxContainer
## Short captions over the top of the board ("Max : Stress → Vitesse 3"),
## coloured by tone (Txt.caption_tone). Up to 3 stacked, each fades out.

const MAX_ITEMS := 3
const HOLD := 2.4


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_BEGIN
	add_theme_constant_override(&"separation", 4)


## Shows [param text] with the colour of [param tone]; [param who] tints a dot.
func push(text_value: String, tone: StringName, who: Color = Color.TRANSPARENT) -> void:
	if text_value == "":
		return
	while get_child_count() >= MAX_ITEMS:
		var old := get_child(0)
		remove_child(old)
		old.queue_free()
	var pill := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Look.INK, 0.9)
	sb.set_corner_radius_all(Look.RADIUS_M)
	sb.border_width_left = 4
	sb.border_color = tone_color(tone)
	sb.content_margin_left = 10
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	pill.add_theme_stylebox_override(&"panel", sb)
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	pill.add_child(row)
	if who.a > 0.0:
		var dot := ColorRect.new()
		dot.color = who
		dot.custom_minimum_size = Vector2(8, 8)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override(&"font_size", Look.FS_M)
	label.add_theme_color_override(&"font_color", Look.TEXT)
	row.add_child(label)
	add_child(pill)
	var look := get_node_or_null(^"/root/Look")
	var hold := float(look.call(&"motion", HOLD)) if look != null else HOLD
	pill.modulate.a = 0.0
	var tw := pill.create_tween()
	tw.tween_property(pill, ^"modulate:a", 1.0, 0.15)
	tw.tween_interval(maxf(hold, 0.9))
	tw.tween_property(pill, ^"modulate:a", 0.0, 0.4)
	tw.tween_callback(pill.queue_free)


func clear() -> void:
	for c in get_children():
		c.queue_free()


## Look colour of a caption tone.
static func tone_color(tone: StringName) -> Color:
	match tone:
		&"success":
			return Look.SUCCESS
		&"warning":
			return Look.WARNING
		&"danger":
			return Look.DANGER
		&"heat":
			return Look.HEAT
		&"cooldown":
			return Look.COOLDOWN
		&"stress":
			return Look.STRESS
		&"boost":
			return Look.BOOST
		&"adrenaline":
			return Look.ADRENALINE
		&"slipstream":
			return Look.SLIPSTREAM
	return Look.INFO
