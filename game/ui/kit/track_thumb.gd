class_name TrackThumb
extends Control
## Small drawing of a track: the road outline fitted to the rect, the start
## line and one dot per corner. Shapes are computed once per track version
## (id + TrackInfo.revision, or a caller key) and cached (at most MAX_CACHED,
## oldest dropped), so lists of any length stay cheap: drawing is a couple
## of polylines.
##
## [codeblock]
## var thumb := TrackThumb.new()
## thumb.set_info(info)                  # TrackInfo from TrackLibrary.list()
## thumb.set_model(model, "lobby:42")    # any TrackModel (e.g. Net.lobby_track())
## [/codeblock]

const MAX_POINTS := 120
const PAD := 0.1
const MAX_CACHED := 256

## Key -> {"road", "corners": PackedVector2Array, "start": Vector2, "size": Vector2} in a unit box.
static var _shapes: Dictionary = {}

## Road colour (transparent = Look.SURFACE_TOP).
var road_color := Color(0, 0, 0, 0)
var _shape: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(88, 60)


## Shows the track of [param info] (loaded through TrackLibrary's cache).
func set_info(info: TrackInfo) -> void:
	if info == null:
		clear()
		return
	var key := "%s@r%d" % [info.id, info.revision]
	if not _shapes.has(key):
		var model := TrackLibrary.load(info.id)
		if model == null:
			clear()
			return
		_remember(key, shape_of(model))
	_shape = _shapes[key]
	queue_redraw()


## Shows [param model]; [param key] caches its shape ("" = model id + document hash).
func set_model(model: TrackModel, key: String = "") -> void:
	if model == null:
		clear()
		return
	if key == "":
		key = "%s#%d" % [model.id, hash(model.document)]
	if not _shapes.has(key):
		_remember(key, shape_of(model))
	_shape = _shapes[key]
	queue_redraw()


func clear() -> void:
	_shape = {}
	queue_redraw()


func has_shape() -> bool:
	return not _shape.is_empty()


## Normalised outline of a model (pure; exposed for tests).
static func shape_of(model: TrackModel) -> Dictionary:
	var baked := model.baked_points()
	var rect := model.bounds()
	var side := maxf(rect.size.x, rect.size.y)
	if baked.size() < 3 or side <= 0.0:
		return {}
	var step := maxi(1, ceili(float(baked.size()) / MAX_POINTS))
	var road := PackedVector2Array()
	for i in range(0, baked.size(), step):
		road.append((baked[i] - rect.position) / side)
	road.append(road[0])
	var corners := PackedVector2Array()
	for c in model.corners():
		corners.append((c.badge_position - rect.position) / side)
	var line := model.start_line()
	var start := ((line.a + line.b) * 0.5 - rect.position) / side if line != null else road[0]
	return {"road": road, "corners": corners, "start": start, "size": rect.size / side}


static func _remember(key: String, shape: Dictionary) -> void:
	_shapes[key] = shape
	while _shapes.size() > MAX_CACHED:
		_shapes.erase(_shapes.keys()[0])


static func cache_size() -> int:
	return _shapes.size()


static func clear_cache() -> void:
	_shapes.clear()


func _draw() -> void:
	if _shape.is_empty():
		draw_line(Vector2(size.x * 0.2, size.y * 0.5), Vector2(size.x * 0.8, size.y * 0.5), Look.LINE, 2.0)
		return
	var unit: Vector2 = _shape["size"]
	var avail := size * (1.0 - 2.0 * PAD)
	var scale_px := minf(avail.x / maxf(unit.x, 0.01), avail.y / maxf(unit.y, 0.01))
	var origin := (size - unit * scale_px) * 0.5
	var pts := PackedVector2Array()
	for p: Vector2 in _shape["road"]:
		pts.append(origin + p * scale_px)
	var width := clampf(minf(size.x, size.y) * 0.07, 2.0, 9.0)
	var road := road_color if road_color.a > 0.0 else Look.SURFACE_TOP
	draw_polyline(pts, Look.INK, width + 3.0, true)
	draw_polyline(pts, road, width, true)
	draw_polyline(pts, Color(Look.KERB_WHITE, 0.35), maxf(1.0, width * 0.15), true)
	for c: Vector2 in _shape["corners"]:
		draw_circle(origin + c * scale_px, maxf(2.5, width * 0.55), Look.RACE_RED)
	var s: Vector2 = origin + (_shape["start"] as Vector2) * scale_px
	draw_rect(Rect2(s - Vector2.ONE * width * 0.6, Vector2.ONE * width * 1.2), Look.KERB_WHITE)
