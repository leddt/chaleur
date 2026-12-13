extends Node2D

## Board background: a large world-space rectangle with the ground shader
## (flat printed field from the TrackGround preset, apron and drop shadows
## from the shared baked masks, see board_masks.gd).

const BoardMasks := preload("res://presentation/board/board_masks.gd")
const SHADER := preload("res://presentation/board/shaders/ground.gdshader")
const EXTENT := 6000.0

var _rect: Rect2
var _mat := ShaderMaterial.new()


func _init() -> void:
	_mat.shader = SHADER
	material = _mat


## Lets the shared masks feed the shader (once, at stage creation).
func bind_masks(masks: BoardMasks) -> void:
	masks.bind(_mat)


func setup(model: TrackModel) -> void:
	var bounds := model.bounds()
	_rect = bounds.grow(EXTENT)
	_mat.set_shader_parameter(&"focus_center", bounds.get_center())
	_mat.set_shader_parameter(&"focus_radius", bounds.size.length() * 0.5)
	restyle(model)
	queue_redraw()


## Theme colours only (uniforms): cheap enough for live editor edits.
func restyle(model: TrackModel) -> void:
	var p := TrackGround.preset(model.ground_theme)
	_mat.set_shader_parameter(&"base_color", p.base)
	_mat.set_shader_parameter(&"accent_color", p.accent)
	_mat.set_shader_parameter(&"vein_color", p.vein)
	_mat.set_shader_parameter(&"contrast", p.contrast)
	_mat.set_shader_parameter(&"apron_strength", p.apron)
	_mat.set_shader_parameter(&"shadow_strength", p.shadow)
	_mat.set_shader_parameter(&"tooth_amount", p.tooth)


func _draw() -> void:
	draw_rect(_rect, Color.WHITE)
