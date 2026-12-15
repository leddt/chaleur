class_name KitKeycap
extends PanelContainer
## Small keyboard-key hint ("Entrée", "Espace", "B"…) shown on buttons and rows.


## Creates a keycap showing [param key_label].
static func make(key_label: String) -> KitKeycap:
	var cap := KitKeycap.new()
	cap.theme_type_variation = &"Keycap"
	var label := Label.new()
	label.text = key_label
	label.add_theme_font_size_override(&"font_size", Look.FS_XS)
	label.add_theme_color_override(&"font_color", Color(Look.TEXT, 0.85))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size.x = 12.0
	cap.add_child(label)
	return cap
