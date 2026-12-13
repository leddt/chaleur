extends RefCounted

## Anti-aliased vector drawing whose soft edge stays about one screen pixel
## at any zoom. Godot feathers anti-aliased lines and discs by a fixed amount
## (~1.25) in the units the points are given in, so world-unit strokes go
## blurry when zoomed in. A board layer that draws through Ink gives its node
## a scale of 1 / k ([method set_detail]); Ink multiplies every coordinate and
## width by k, so the feather is ~1.25 / k world units. Canvases without that
## scale (editor ghost, swatches, mask bake) draw at k = 1.

## Rim drawn around filled polygons (world units): anti-aliases their edges.
const RIM := 0.5
const MIN_DETAIL := 0.25
const MAX_DETAIL := 4.0


## Detail factor for a camera zoom: a power of two near the zoom, kept while
## the zoom stays within ~0.6 octave of [param current] (no flapping).
static func detail_for(zoom: float, current: float) -> float:
	var z := clampf(zoom, MIN_DETAIL, MAX_DETAIL)
	if current > 0.0 and absf(log(z / current) / log(2.0)) < 0.6:
		return current
	return clampf(pow(2.0, roundf(log(z) / log(2.0))), MIN_DETAIL, MAX_DETAIL)


## Applies detail [param k] to [param node] (scale 1 / k); true if it changed.
static func set_detail(node: Node2D, k: float) -> bool:
	var s := Vector2(1.0 / k, 1.0 / k)
	if node.scale.is_equal_approx(s):
		return false
	node.scale = s
	node.queue_redraw()
	return true


static func k(canvas: CanvasItem) -> float:
	var s: Vector2 = canvas.get(&"scale")
	return 1.0 / s.x if s.x > 0.0 else 1.0


static func polyline(canvas: CanvasItem, pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	var s := k(canvas)
	canvas.draw_polyline(Transform2D(0.0, Vector2(s, s), 0.0, Vector2.ZERO) * pts, color, width * s, true)


static func line(canvas: CanvasItem, a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var s := k(canvas)
	canvas.draw_line(a * s, b * s, color, width * s, true)


static func circle(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	var s := k(canvas)
	canvas.draw_circle(center * s, radius * s, color, true, -1.0, true)


## Plain polygon (no rim: inner pieces whose edges another stroke covers).
static func polygon(canvas: CanvasItem, pts: PackedVector2Array, color: Color) -> void:
	if pts.size() >= 3:
		var s := k(canvas)
		canvas.draw_colored_polygon(Transform2D(0.0, Vector2(s, s), 0.0, Vector2.ZERO) * pts, color)


## Polygon with an anti-aliased rim in its own colour (crisp edge, no stairs).
static func fill(canvas: CanvasItem, pts: PackedVector2Array, color: Color) -> void:
	if pts.size() < 3:
		return
	polygon(canvas, pts, color)
	outline(canvas, pts, color, RIM)


## Closed anti-aliased outline.
static func outline(canvas: CanvasItem, pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	var ring := pts.duplicate()
	ring.append(pts[0])
	polyline(canvas, ring, color, width)


## Rect [param r] in the local frame [param xf], filled with a rim.
static func rect(canvas: CanvasItem, xf: Transform2D, r: Rect2, color: Color) -> void:
	fill(canvas, quad(xf, r), color)


static func quad(xf: Transform2D, r: Rect2) -> PackedVector2Array:
	return xf * PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
