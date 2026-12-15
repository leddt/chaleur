extends Node2D

## Faint, soft drifting cloud shade over the whole board (above cars, below
## badges): large smooth blobs only, so the printed board still breathes.
## The drift is advanced here (shader TIME wraps every hour: no jump).

const SHADER := preload("res://presentation/board/shaders/cloud_shadows.gdshader")
const EXTENT := 6000.0
const WIND := Vector2(1.0, 0.3)
const SPEED := 14.0

var _rect: Rect2
var _mat := ShaderMaterial.new()
var _time := 0.0


func _init() -> void:
	_mat.shader = SHADER
	material = _mat


func setup(model: TrackModel) -> void:
	_rect = model.bounds().grow(EXTENT)
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	_mat.set_shader_parameter(&"drift", WIND * (_time * SPEED))


func _draw() -> void:
	draw_rect(_rect, Color.WHITE)
