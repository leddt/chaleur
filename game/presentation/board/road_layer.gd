extends Node2D

## Road body: soft drop shadow, race-line lip and outer edge, then the asphalt
## band with the grain shader. Static: drawn once per track.

const PaintCanvas := preload("res://presentation/board/paint_canvas.gd")
const ASPHALT_SHADER := preload("res://presentation/board/shaders/asphalt.gdshader")

const SHADOW_OFFSET := Vector2(3.0, 6.0)
const SHADOW_GROW := 5.0
const SHADOW_ALPHA := 0.3
## Pale lip on the race-line side; wider than kerbs so it stays visible past them.
const RACE_LIP_WIDTH := 7.25
const OUTER_LIP_WIDTH := 1.5

var _model: TrackModel


func setup(model: TrackModel) -> void:
	_model = model
	for child in get_children():
		child.queue_free()
	var shadow := CanvasGroup.new()
	shadow.name = "Shadow"
	shadow.self_modulate = Color(1, 1, 1, SHADOW_ALPHA)
	shadow.add_child(PaintCanvas.new(_draw_shadow, "ShadowShape"))
	add_child(shadow)
	add_child(PaintCanvas.new(_draw_lips, "Lips"))
	var asphalt := PaintCanvas.new(_draw_asphalt, "Asphalt")
	var mat := ShaderMaterial.new()
	mat.shader = ASPHALT_SHADER
	mat.set_shader_parameter("base_color", model.style.asphalt)
	mat.set_shader_parameter("dark_color", model.style.grain_dark)
	mat.set_shader_parameter("light_color", model.style.grain_light)
	asphalt.material = mat
	add_child(asphalt)


## Opaque shape; the parent CanvasGroup makes it translucent as a whole.
func _draw_shadow(canvas: CanvasItem) -> void:
	var shadow := PackedVector2Array()
	for p in TrackSegmenter.unique_loop(_model.baked_points()):
		shadow.append(p + SHADOW_OFFSET)
	_band(canvas, shadow, TrackGeometry.ROAD_HALF_WIDTH + SHADOW_GROW, Color.BLACK)


func _draw_asphalt(canvas: CanvasItem) -> void:
	_band(canvas, TrackSegmenter.unique_loop(_model.baked_points()), TrackGeometry.ROAD_HALF_WIDTH, Color.WHITE)


## Race-line lip (switches side in flipped sectors) and thin dark outer edge.
func _draw_lips(canvas: CanvasItem) -> void:
	var seg := _model.segmentation
	var hw := TrackGeometry.ROAD_HALF_WIDTH
	var race_color := _model.style.race_line
	var edge_color := _model.style.asphalt_edge()
	var race_run := PackedVector2Array()
	var outer_run := PackedVector2Array()
	var prev_flipped := false
	for i in seg.samples.size():
		var s := seg.samples[i]
		var flipped := _model.geom_race_line_flipped(seg.space_index_at_offset(s.cum))
		if i > 0 and flipped != prev_flipped:
			_stroke(canvas, race_run, race_color, RACE_LIP_WIDTH)
			_stroke(canvas, outer_run, edge_color, OUTER_LIP_WIDTH)
			race_run = PackedVector2Array()
			outer_run = PackedVector2Array()
		prev_flipped = flipped
		var race_n := -s.inside if flipped else s.inside
		race_run.append(s.pos + race_n * (hw + RACE_LIP_WIDTH * 0.5))
		outer_run.append(s.pos - race_n * (hw + OUTER_LIP_WIDTH * 0.5))
	_stroke(canvas, race_run, race_color, RACE_LIP_WIDTH)
	_stroke(canvas, outer_run, edge_color, OUTER_LIP_WIDTH)


## Closed thick band along a loop (circles fill the polyline joints).
static func _band(canvas: CanvasItem, loop: PackedVector2Array, half_width: float, color: Color) -> void:
	if loop.size() < 3:
		return
	for p in loop:
		canvas.draw_circle(p, half_width, color, true, -1.0, true)
	var closed := loop.duplicate()
	closed.append(loop[0])
	canvas.draw_polyline(closed, color, half_width * 2.0, true)


static func _stroke(canvas: CanvasItem, run: PackedVector2Array, color: Color, width: float) -> void:
	if run.size() < 2:
		return
	for p in run:
		canvas.draw_circle(p, width * 0.5, color, true, -1.0, true)
	canvas.draw_polyline(run, color, width, true)
