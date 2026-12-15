extends RefCounted

## The printed track layers of a board stage and their shared soft masks:
## ground, road, markings, scenery, clouds (see README.md "Look"). The stage
## adds the nodes in its draw order; this object sets them up for a track,
## refreshes them after editor edits and keeps their strokes crisp at the
## camera zoom (ink.gd).

const Ink := preload("res://presentation/board/ink.gd")
const GroundLayer := preload("res://presentation/board/ground_layer.gd")
const RoadLayer := preload("res://presentation/board/road_layer.gd")
const MarkingsLayer := preload("res://presentation/board/markings_layer.gd")
const DecorLayer := preload("res://presentation/board/decor_layer.gd")
const CloudLayer := preload("res://presentation/board/cloud_layer.gd")
const BoardMasks := preload("res://presentation/board/board_masks.gd")

var masks := BoardMasks.new()
var ground := GroundLayer.new()
var road := RoadLayer.new()
var markings := MarkingsLayer.new()
var decor := DecorLayer.new()
var clouds := CloudLayer.new()
var _detail := 1.0


func _init() -> void:
	ground.bind_masks(masks)
	road.bind_masks(masks)
	markings.bind_masks(masks)


## Every layer for [param model]; [param same_track] keeps the current masks
## until the new ones are baked; [param dim]: BoardMasks.DIM_* (live edits).
func setup(model: TrackModel, same_track: bool, dim: int = 0) -> void:
	ground.setup(model)
	road.setup(model)
	markings.setup(model)
	decor.setup(model)
	clouds.setup(model)
	masks.request(model, same_track, dim)


## Scenery changed in place: rebuild it and re-bake its shadows.
func redecorate(model: TrackModel, dim: int = 0) -> void:
	decor.setup(model)
	masks.request(model, true, dim)


## Kerbs and lines changed in place.
func remark(model: TrackModel) -> void:
	markings.setup(model)


## Colours or ground theme changed: uniforms and small redraws only.
func restyle(model: TrackModel) -> void:
	ground.restyle(model)
	road.restyle(model)
	markings.restyle(model)
	decor.restyle(model)


## Camera zoom changed: redraws the stroked layers when their detail band
## changes (soft edges stay about a pixel wide).
func set_zoom(zoom: float) -> void:
	var k := Ink.detail_for(zoom, _detail)
	if k == _detail:
		return
	_detail = k
	road.set_detail(k)
	markings.set_detail(k)
	decor.set_detail(k)
