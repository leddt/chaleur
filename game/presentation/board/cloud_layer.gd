extends Node2D

## Drifting cloud shadows over the whole board (above cars, below badges).

const SHADER := preload("res://presentation/board/shaders/cloud_shadows.gdshader")
const EXTENT := 6000.0

var _rect: Rect2


func setup(model: TrackModel) -> void:
	_rect = model.bounds().grow(EXTENT)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	material = mat
	queue_redraw()


func _draw() -> void:
	draw_rect(_rect, Color.WHITE)
