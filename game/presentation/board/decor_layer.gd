extends Node2D

## Scenery, flat vector illustration: rocks and bleachers drawn once
## (decor_rocks.gd, decor_bleachers.gd), then the crowd and the tree canopies
## as animated MultiMeshes (decor_bleachers.gd, decor_trees.gd). Drop shadows
## are baked into the shared ground masks (board_masks.gd).

const Ink := preload("res://presentation/board/ink.gd")
const PaintCanvas := preload("res://presentation/board/paint_canvas.gd")
const DecorBatch := preload("res://presentation/board/decor_batch.gd")
const Rocks := preload("res://presentation/board/decor_rocks.gd")
const Bleachers := preload("res://presentation/board/decor_bleachers.gd")
const Trees := preload("res://presentation/board/decor_trees.gd")
const CROWD_SHADER := preload("res://presentation/board/shaders/crowd.gdshader")

var _model: TrackModel
var _rock_base: Color
var _fronts: Dictionary = {} ## bleachers item -> road side (+1 / -1)
var _static := PaintCanvas.new(_draw_static, "Static")
var _crowd: MultiMeshInstance2D
var _canopies: MultiMeshInstance2D


func _init() -> void:
	add_child(_static)


## Rebuilds every item (scenery added, moved or removed).
func setup(model: TrackModel) -> void:
	_model = model
	for node: Node in [_crowd, _canopies]:
		if node != null:
			remove_child(node)
			node.free()
	var crowd := DecorBatch.new()
	_fronts.clear()
	for item in model.decorations:
		if item.type == TrackDecor.BLEACHERS:
			_fronts[item] = Bleachers.front_sign(item, model)
			Bleachers.add_crowd(crowd, item, _fronts[item])
	_crowd = crowd.build("Crowd", CROWD_SHADER)
	add_child(_crowd)
	_canopies = Trees.build(model)
	add_child(_canopies)
	restyle(model)


## Stroke detail for the camera zoom (ink.gd): crisp edges at any zoom.
func set_detail(k: float) -> void:
	Ink.set_detail(_static, k)


## Colours only: canopy uniforms and a redraw of rocks and bleachers.
func restyle(model: TrackModel) -> void:
	_model = model
	_rock_base = Rocks.base_color(model.ground_theme)
	if _canopies != null:
		Trees.restyle(_canopies.material as ShaderMaterial, model.style)
	_static.queue_redraw()


func _draw_static(canvas: CanvasItem) -> void:
	if _model == null:
		return
	for item in _model.decorations:
		match item.type:
			TrackDecor.ROCK:
				Rocks.draw(canvas, item, _rock_base)
			TrackDecor.BLEACHERS:
				Bleachers.draw(canvas, item, _model.style, float(_fronts.get(item, 1.0)))
