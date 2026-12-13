extends Node2D

## Board background: a large world-space rectangle with the ground shader.

const SHADER := preload("res://presentation/board/shaders/ground.gdshader")
const EXTENT := 6000.0

var _rect: Rect2


func setup(model: TrackModel) -> void:
	var bounds := model.bounds()
	_rect = bounds.grow(EXTENT)
	var p := TrackGround.preset(model.ground_theme)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("base_color", p.base)
	mat.set_shader_parameter("accent_color", p.accent)
	mat.set_shader_parameter("vein_color", p.vein)
	mat.set_shader_parameter("pattern_scale", p.pattern_scale)
	mat.set_shader_parameter("contrast", p.contrast)
	mat.set_shader_parameter("vein_strength", p.vein_strength)
	mat.set_shader_parameter("grit_amount", p.grit)
	mat.set_shader_parameter("focus_center", bounds.get_center())
	mat.set_shader_parameter("focus_radius", bounds.size.length() * 0.5)
	material = mat
	queue_redraw()


func _draw() -> void:
	draw_rect(_rect, Color.WHITE)
