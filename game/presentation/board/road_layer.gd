extends Node2D

## Road body, printed: a thin ink keyline around the whole road, the pale
## race-line lip and the dark outer lip, then the flat asphalt band. The drop
## shadow lives in the ground's baked masks; scenery shadows that reach the
## road darken asphalt and lips alike (masks bound to both materials).

const BoardMasks := preload("res://presentation/board/board_masks.gd")
const Ink := preload("res://presentation/board/ink.gd")
const PaintCanvas := preload("res://presentation/board/paint_canvas.gd")
const ASPHALT_SHADER := preload("res://presentation/board/shaders/asphalt.gdshader")
const SURFACE_SHADER := preload("res://presentation/board/shaders/surface_shadow.gdshader")

## Pale lip on the race-line side; wider than kerbs so it stays visible past them.
const RACE_LIP_WIDTH := 7.25
const OUTER_LIP_WIDTH := 2.0
const KEYLINE := 1.2
const KEYLINE_DARKEN := 0.35
## Pale lips that barely separate from the ground (snow) get a darker,
## slightly wider keyline.
const LOW_CONTRAST := 1.3
const LOW_CONTRAST_DARKEN := 0.6

var _model: TrackModel
var _lips := PaintCanvas.new(_draw_lips, "Lips")
var _asphalt := PaintCanvas.new(_draw_asphalt, "Asphalt")
var _asphalt_mat := ShaderMaterial.new()
var _lips_mat := ShaderMaterial.new()


func _init() -> void:
	_lips_mat.shader = SURFACE_SHADER
	_lips.material = _lips_mat
	_asphalt_mat.shader = ASPHALT_SHADER
	_asphalt.material = _asphalt_mat
	add_child(_lips)
	add_child(_asphalt)


func bind_masks(masks: BoardMasks) -> void:
	masks.bind(_asphalt_mat)
	masks.bind(_lips_mat)


func setup(model: TrackModel) -> void:
	restyle(model)
	_asphalt.queue_redraw()


## Stroke detail for the camera zoom (ink.gd): crisp edges at any zoom.
func set_detail(k: float) -> void:
	Ink.set_detail(_lips, k)
	Ink.set_detail(_asphalt, k)


## Colours only: asphalt uniforms and a redraw of the lips.
func restyle(model: TrackModel) -> void:
	_model = model
	_asphalt_mat.set_shader_parameter(&"base_color", model.style.asphalt)
	_asphalt_mat.set_shader_parameter(&"dark_color", model.style.grain_dark)
	_asphalt_mat.set_shader_parameter(&"light_color", model.style.grain_light)
	var shadow := TrackGround.preset(model.ground_theme).shadow
	_asphalt_mat.set_shader_parameter(&"shadow_strength", shadow)
	_lips_mat.set_shader_parameter(&"shadow_strength", shadow)
	_lips.queue_redraw()


func _draw_asphalt(canvas: CanvasItem) -> void:
	if _model != null:
		_band(canvas, TrackSegmenter.unique_loop(_model.baked_points()), TrackGeometry.ROAD_HALF_WIDTH, Color.WHITE)


## Keyline under everything, then the race-line lip (switches side in
## flipped sectors) and the dark outer lip.
func _draw_lips(canvas: CanvasItem) -> void:
	if _model == null:
		return
	var seg := _model.segmentation
	var hw := TrackGeometry.ROAD_HALF_WIDTH
	var race_run := PackedVector2Array()
	var outer_run := PackedVector2Array()
	var key_race := PackedVector2Array()
	var key_outer := PackedVector2Array()
	var runs: Array[Array] = []
	var prev_flipped := false
	for i in seg.samples.size():
		var s := seg.samples[i]
		var flipped := _model.geom_race_line_flipped(seg.space_index_at_offset(s.cum))
		if i > 0 and flipped != prev_flipped:
			runs.append([race_run, outer_run, key_race, key_outer])
			race_run = PackedVector2Array()
			outer_run = PackedVector2Array()
			key_race = PackedVector2Array()
			key_outer = PackedVector2Array()
		prev_flipped = flipped
		var race_n := -s.inside if flipped else s.inside
		race_run.append(s.pos + race_n * (hw + RACE_LIP_WIDTH * 0.5))
		outer_run.append(s.pos - race_n * (hw + OUTER_LIP_WIDTH * 0.5))
		key_race.append(s.pos + race_n * (hw + RACE_LIP_WIDTH + KEYLINE * 0.5))
		key_outer.append(s.pos - race_n * (hw + OUTER_LIP_WIDTH + KEYLINE * 0.5))
	runs.append([race_run, outer_run, key_race, key_outer])
	var edge_color := _model.style.asphalt_edge()
	var ground := TrackGround.preset(_model.ground_theme).base
	var faint := BoardStyle.contrast(_model.style.race_line, ground) < LOW_CONTRAST
	var ink := edge_color.darkened(LOW_CONTRAST_DARKEN if faint else KEYLINE_DARKEN)
	var key_w := KEYLINE * (2.0 if faint else 1.6)
	for r in runs:
		_stroke(canvas, r[2], ink, key_w)
		_stroke(canvas, r[3], ink, key_w)
	for r in runs:
		_stroke(canvas, r[0], _model.style.race_line, RACE_LIP_WIDTH)
		_stroke(canvas, r[1], edge_color, OUTER_LIP_WIDTH)


## Closed thick band along a loop (discs fill the polyline joints).
static func _band(canvas: CanvasItem, loop: PackedVector2Array, half_width: float, color: Color) -> void:
	if loop.size() < 3:
		return
	for p in loop:
		Ink.circle(canvas, p, half_width, color)
	var closed := loop.duplicate()
	closed.append(loop[0])
	Ink.polyline(canvas, closed, color, half_width * 2.0)


static func _stroke(canvas: CanvasItem, run: PackedVector2Array, color: Color, width: float) -> void:
	if run.size() < 2:
		return
	# Thin strokes: polyline only (joint discs would make AA bumps).
	if width >= 4.0:
		for p in run:
			Ink.circle(canvas, p, width * 0.5, color)
	Ink.polyline(canvas, run, color, width)
