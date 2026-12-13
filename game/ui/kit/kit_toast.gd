class_name KitToast
extends PanelContainer
## Small transient notification (top-centre stack): info, success, warning, danger.
##
## [codeblock]
## KitToast.show_on(self, "Partie sauvegardée", &"success")
## KitToast.show_on(self, Txt.reason(result.reason, result.reason_args), &"warning")
## [/codeblock]

const _KINDS := {
	&"info": [&"info", Look.INFO],
	&"success": [&"check", Look.SUCCESS],
	&"warning": [&"warning", Look.WARNING],
	&"danger": [&"warning", Look.DANGER],
}
const _STACK_NAME := &"KitToastStack"


## Shows [param text] for [param seconds] on [param host]'s window.
static func show_on(host: Node, text: String, kind: StringName = &"info", seconds: float = 2.6) -> KitToast:
	var toast := KitToast.new()
	toast._build(text, kind)
	_stack(host).add_child(toast)
	toast._run(seconds)
	return toast


## Removes every visible toast (e.g. on screen change).
static func clear_all(host: Node) -> void:
	var layer := host.get_tree().root.get_node_or_null(NodePath(_STACK_NAME))
	if layer != null:
		for toast in layer.get_child(0).get_children():
			toast.queue_free()


static func _stack(host: Node) -> VBoxContainer:
	var root := host.get_tree().root
	var layer := root.get_node_or_null(NodePath(_STACK_NAME)) as CanvasLayer
	if layer == null:
		layer = CanvasLayer.new()
		layer.name = _STACK_NAME
		layer.layer = 90
		root.add_child(layer)
		var box := VBoxContainer.new()
		box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		box.grow_horizontal = Control.GROW_DIRECTION_BOTH
		box.offset_top = 64
		box.add_theme_constant_override(&"separation", 8)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(box)
	return layer.get_child(0) as VBoxContainer


func _build(text: String, kind: StringName) -> void:
	var spec: Array = _KINDS.get(kind, _KINDS[&"info"])
	var accent: Color = spec[1]
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Look.INK, 0.96)
	sb.set_corner_radius_all(Look.RADIUS_M)
	sb.border_width_left = 4
	sb.border_color = accent
	sb.content_margin_left = 14
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 4)
	sb.anti_aliasing = true
	add_theme_stylebox_override(&"panel", sb)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	add_child(row)
	var icon := TextureRect.new()
	icon.texture = Icons.tex(spec[0], 22, accent)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(icon)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", Look.FS_M)
	row.add_child(label)


func _run(seconds: float) -> void:
	modulate.a = 0.0
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, ^"modulate:a", 1.0, Look.T_MED)
	tw.tween_interval(seconds)
	tw.tween_property(self, ^"modulate:a", 0.0, Look.T_MED)
	tw.tween_callback(queue_free)
