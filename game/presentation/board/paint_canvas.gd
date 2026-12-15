extends Node2D

## A Node2D that draws through a Callable(canvas: CanvasItem). Lets one layer
## script own several ordered/static draw surfaces (e.g. one with a material).

var paint: Callable


func _init(p_paint: Callable, p_name: String) -> void:
	paint = p_paint
	name = p_name


func _draw() -> void:
	paint.call(self)
