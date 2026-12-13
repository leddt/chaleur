class_name TrackEditorState
extends RefCounted
## Editor view state shared by the tools, the overlay and the inspectors:
## current mode, selections, decoration brush, and the latest built model.

## Selection or tool changed (inspectors, overlay, status bar refresh).
signal selection_changed

const SpaceEdit := preload("res://ui/screens/track_editor/space_edit.gd")

enum Mode { TRACE, SPACES, SECTORS, DECOR, COLORS, SETTINGS }

const SELECT := "select"
const BRUSHES: Array[String] = [SELECT, TrackDecor.TREE, TrackDecor.ROCK, TrackDecor.BLEACHERS]

var mode: Mode = Mode.TRACE
## Selected control point (Tracé).
var point := 0
## Selected geometric space (Cases), -1 = none.
var space := -1
## Selected sector index (Secteurs), -1 = none.
var sector := -1
## Selected decoration indices (Décor).
var decor: Array[int] = []
## Décor tool: SELECT or a decoration type to place.
var brush := SELECT
## Seed of the next placed item per type (shown on the palette and the ghost).
var place_seeds: Dictionary = {}
var ghost_pos := Vector2.ZERO
var ghost_on := false
## Marquee selection in progress (world rect).
var marquee := Rect2()
var marquee_on := false
var show_numbers := true
var show_cars := true
## Model of the document as last built (may lag a drag by a few frames).
var model: TrackModel
## Live centerline while the model lags behind the spline (drag in progress).
var live_baked := PackedVector2Array()


func _init() -> void:
	for t in TrackDecor.TYPES:
		roll_seed(t)


func set_mode(m: Mode) -> void:
	if m == mode:
		return
	mode = m
	ghost_on = false
	marquee_on = false
	selection_changed.emit()


func space_count() -> int:
	return model.space_count() if model != null else 0


func select_point(i: int) -> void:
	point = i
	selection_changed.emit()


func select_space(s: int) -> void:
	space = s
	selection_changed.emit()


func select_sector(i: int) -> void:
	sector = i
	selection_changed.emit()


func set_decor_selection(indices: Array) -> void:
	decor.clear()
	for i: Variant in indices:
		if not int(i) in decor:
			decor.append(int(i))
	selection_changed.emit()


func set_brush(b: String) -> void:
	brush = b if b in BRUSHES else SELECT
	if brush != SELECT:
		decor.clear()
	ghost_on = false
	selection_changed.emit()


func is_placing() -> bool:
	return brush != SELECT


## New random look for the next item of [param type_id].
func roll_seed(type_id: String) -> void:
	place_seeds[type_id] = randi_range(1, 0x7fffffff)


func place_seed(type_id: String) -> int:
	return int(place_seeds.get(type_id, 1))


## Keeps every selection valid for [param ed] (after undo, deletes, reshapes).
func clamp_to(ed: TrackEditorDoc) -> void:
	point = clampi(point, 0, maxi(ed.doc.spline.point_count() - 1, 0))
	var n := space_count()
	if space >= n:
		space = -1
	var kept: Array[int] = []
	for i in decor:
		if i >= 0 and i < ed.doc.decorations.size() and not i in kept:
			kept.append(i)
	decor = kept
	if sector >= 0 and sector >= SpaceEdit.sectors(ed.doc, n).size():
		sector = -1

