extends ColorRect
## Full-screen coloured vignette flash (spin-out, finish). Fire and forget.

const ScreenFlash := preload("res://presentation/fx/screen_flash.gd")
const SHADER := """
shader_type canvas_item;
uniform vec4 tint : source_color;
uniform float strength = 1.0;
void fragment() {
	vec2 d = UV - vec2(0.5);
	float v = smoothstep(0.25, 0.75, length(d) * 1.25);
	COLOR = vec4(tint.rgb, tint.a * v * strength);
}
"""

static var _material: ShaderMaterial


## Flashes [param color] around the screen edges of [param layer].
static func flash(layer: Control, color: Color, seconds: float = 0.7) -> void:
	if not layer.is_inside_tree():
		return
	var look := layer.get_node_or_null(^"/root/Look")
	var t := float(look.call(&"motion", seconds)) if look != null else seconds
	if t <= 0.0:
		return
	var rect: ColorRect = ScreenFlash.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _material == null:
		var sh := Shader.new()
		sh.code = SHADER
		_material = ShaderMaterial.new()
		_material.shader = sh
	rect.material = _material.duplicate()
	rect.material.set_shader_parameter(&"tint", color)
	layer.add_child(rect)
	var tw := rect.create_tween()
	tw.tween_method(func(v: float) -> void: rect.material.set_shader_parameter(&"strength", v), 0.0, 1.0, t * 0.2)
	tw.tween_method(func(v: float) -> void: rect.material.set_shader_parameter(&"strength", v), 1.0, 0.0, t * 0.8)
	tw.tween_callback(rect.queue_free)
