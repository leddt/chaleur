class_name TrackLine
extends RefCounted

## A line across the road (start/finish line, corner line), edge to edge.

## Edge on the inside of the loop.
var a: Vector2
## Edge on the outside of the loop.
var b: Vector2
## Driving direction at the line.
var forward: Vector2


func _init(p_a: Vector2, p_b: Vector2, p_forward: Vector2) -> void:
	a = p_a
	b = p_b
	forward = p_forward


func center() -> Vector2:
	return a.lerp(b, 0.5)
