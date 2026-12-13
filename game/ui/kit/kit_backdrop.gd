class_name KitBackdrop
extends Control
## Screen background: deep asphalt gradient + static paper grain and a soft
## vignette (the v1 "printed" signature). Add first in a screen, full rect.

const GRAIN := preload("res://ui/theme/paper_grain.gdshader")

## Grain strength (0 = off).
@export var grain: float = 0.06
## Vignette strength.
@export var vignette: float = 0.28


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var overlay := ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = GRAIN
	mat.set_shader_parameter(&"grain_amount", grain)
	mat.set_shader_parameter(&"vignette_amount", vignette)
	overlay.material = mat
	add_child(overlay)


func _draw() -> void:
	var top := Look.ASPHALT
	var bottom := Look.BG
	var colors := PackedColorArray([top, top, bottom, bottom])
	var pts := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
	draw_polygon(pts, colors)
