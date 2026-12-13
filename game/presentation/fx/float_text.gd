extends Label
## Rising, fading label ("−2 Chaleur", "+1 Moteur") spawned at a screen point.
##
## [codeblock]
## FloatText.spawn(fx_layer, "−2", Look.HEAT, badge.get_global_rect().get_center())
## [/codeblock]

const FloatText := preload("res://presentation/fx/float_text.gd")


## Spawns the text on [param layer] centred on [param at] (global). Fire and forget.
static func spawn(layer: Control, text_value: String, color: Color, at: Vector2, rise: float = 46.0,
		font_size: int = Look.FS_L) -> void:
	_spawn(layer, text_value, color, at, rise, font_size, false)


## Same, but [param at] is the middle of the label's LEFT edge (beside a
## widget, e.g. to the right of a standings row).
static func spawn_beside(layer: Control, text_value: String, color: Color, at: Vector2, rise: float = 18.0,
		font_size: int = Look.FS_M) -> void:
	_spawn(layer, text_value, color, at, rise, font_size, true)


static func _spawn(layer: Control, text_value: String, color: Color, at: Vector2, rise: float, font_size: int,
		left_anchor: bool) -> void:
	if not layer.is_inside_tree():
		return
	var seconds := _motion(layer, 1.1)
	if seconds <= 0.0:
		return
	var label: Label = FloatText.new()
	label.text = text_value
	label.theme_type_variation = &"Heading"
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", Color(Look.INK, 0.9))
	label.add_theme_constant_override(&"outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(label)
	label.reset_size()
	label.global_position = at - (Vector2(0.0, label.size.y * 0.5) if left_anchor else label.size * 0.5)
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2.ONE * 0.6
	var tw := label.create_tween().set_parallel()
	tw.tween_property(label, ^"scale", Vector2.ONE, seconds * 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, ^"position:y", label.position.y - rise, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, ^"modulate:a", 0.0, seconds * 0.4).set_delay(seconds * 0.6)
	tw.chain().tween_callback(label.queue_free)


static func _motion(node: Node, seconds: float) -> float:
	var look := node.get_node_or_null(^"/root/Look")
	return float(look.call(&"motion", seconds)) if look != null else seconds
