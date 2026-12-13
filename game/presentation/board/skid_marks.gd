extends Node2D

## Persistent tyre marks on the asphalt (spin-outs). Old marks fade away.

const WIDTH := 2.4
const COLOR := Color(0.06, 0.06, 0.07, 0.5)
const LIFETIME := 40.0
const FADE := 8.0

var _strokes: Dictionary = {} ## id -> PackedVector2Array
var _ages: Dictionary = {} ## id -> float (seconds)
var _next_id := 0


## Starts a stroke and returns its id for add_point.
func begin_stroke() -> int:
	_next_id += 1
	_strokes[_next_id] = PackedVector2Array()
	_ages[_next_id] = 0.0
	return _next_id


func add_point(stroke: int, pos: Vector2) -> void:
	if not _strokes.has(stroke):
		return
	var pts: PackedVector2Array = _strokes[stroke]
	if pts.is_empty() or pts[pts.size() - 1].distance_squared_to(pos) > 1.0:
		pts.append(pos)
		_strokes[stroke] = pts


func clear() -> void:
	_strokes.clear()
	_ages.clear()
	queue_redraw()


func _process(delta: float) -> void:
	if _strokes.is_empty():
		return
	for id: int in _ages.keys():
		var age: float = _ages[id] + delta
		if age > LIFETIME:
			_ages.erase(id)
			_strokes.erase(id)
		else:
			_ages[id] = age
	queue_redraw()


func _draw() -> void:
	for id: int in _strokes.keys():
		var pts: PackedVector2Array = _strokes[id]
		if pts.size() < 2:
			continue
		var c := COLOR
		c.a *= clampf((LIFETIME - float(_ages[id])) / FADE, 0.0, 1.0)
		draw_polyline(pts, c, WIDTH, true)
