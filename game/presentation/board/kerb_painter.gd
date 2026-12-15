extends RefCounted

## Red/cream slanted kerb stripes along the road edges of flagged spaces
## (document `kerbs`, geometric inside/outside edges), printed cleanly: a
## continuous kerb_b band underneath (no hairline gaps between stripes at any
## zoom), kerb_a stripes on top and a thin dark keyline on the outer edge.

const Ink := preload("res://presentation/board/ink.gd")

const THICKNESS := 5.5
const STRIPE_LEN := 9.0
const SLANT := 3.5
const KEYLINE := Color(0.08, 0.08, 0.09, 0.85)
const KEYLINE_WIDTH := 1.3


static func draw(canvas: CanvasItem, model: TrackModel) -> void:
	var seg := model.segmentation
	var hw := TrackGeometry.ROAD_HALF_WIDTH
	var a := model.style.kerb_a
	var b := model.style.kerb_b
	var inner_edge := PackedVector2Array()
	var inner_out := PackedVector2Array()
	var outer_edge := PackedVector2Array()
	var outer_out := PackedVector2Array()
	var prev := Vector2i(-1, -1)
	for s in seg.samples:
		var inside := s.inside.normalized() if s.inside.length_squared() >= 0.0001 else Vector2.UP
		var sides := _sides(model, seg.space_index_at_offset(s.cum))
		if sides != prev:
			_flush(canvas, prev, inner_edge, inner_out, outer_edge, outer_out, a, b)
			inner_edge = PackedVector2Array()
			inner_out = PackedVector2Array()
			outer_edge = PackedVector2Array()
			outer_out = PackedVector2Array()
		prev = sides
		if sides.x != 0:
			inner_edge.append(s.pos + inside * hw)
			inner_out.append(inside)
		if sides.y != 0:
			outer_edge.append(s.pos - inside * hw)
			outer_out.append(-inside)
	_flush(canvas, prev, inner_edge, inner_out, outer_edge, outer_out, a, b)


static func _sides(model: TrackModel, geom_space: int) -> Vector2i:
	var k := model.geom_kerb(geom_space)
	if k == null:
		return Vector2i.ZERO
	return Vector2i(1 if k.inside else 0, 1 if k.outside else 0)


static func _flush(
	canvas: CanvasItem, sides: Vector2i,
	inner_edge: PackedVector2Array, inner_out: PackedVector2Array,
	outer_edge: PackedVector2Array, outer_out: PackedVector2Array,
	a: Color, b: Color
) -> void:
	if sides.x > 0:
		_stripes(canvas, inner_edge, inner_out, a, b)
	if sides.y > 0:
		_stripes(canvas, outer_edge, outer_out, a, b)


## `edge` = asphalt lip points; `outward` = unit normals pointing off the road.
static func _stripes(
	canvas: CanvasItem, edge: PackedVector2Array, outward: PackedVector2Array, a: Color, b: Color
) -> void:
	var n := edge.size()
	if n < 2:
		return
	var key := PackedVector2Array()
	var band := PackedVector2Array()
	for i in n:
		band.append(edge[i] + outward[i].normalized() * THICKNESS * 0.5)
		key.append(edge[i] + outward[i].normalized() * (THICKNESS + 0.5))
	Ink.polyline(canvas, key, KEYLINE, KEYLINE_WIDTH)
	Ink.polyline(canvas, band, b, THICKNESS)
	var cum := PackedFloat32Array([0.0])
	for i in range(1, n):
		cum.append(cum[i - 1] + edge[i].distance_to(edge[i - 1]))
	var total := cum[n - 1]
	var t := 0.0
	var stripe := 0
	while t < total - 0.001:
		var t1 := minf(t + STRIPE_LEN, total)
		var i0 := _index_at(cum, t)
		var i1 := _index_at(cum, t1)
		var p0 := _lerp_at(edge, cum, i0, t)
		var p1 := _lerp_at(edge, cum, i1, t1)
		var o0 := _lerp_at(outward, cum, i0, t).normalized()
		var o1 := _lerp_at(outward, cum, i1, t1).normalized()
		var tang0 := _tangent(edge, i0)
		var tang1 := _tangent(edge, i1)
		var poly := PackedVector2Array([
			p0, p1, p1 + o1 * THICKNESS + tang1 * SLANT, p0 + o0 * THICKNESS + tang0 * SLANT,
		])
		# Tight bends can twist a slanted stripe: skip it rather than fail.
		if stripe % 2 == 0 and _simple_quad(poly):
			Ink.fill(canvas, poly, a)
		t = t1
		stripe += 1


## Convex enough to triangulate: both diagonals cross (not twisted or flat).
static func _simple_quad(q: PackedVector2Array) -> bool:
	return Geometry2D.segment_intersects_segment(q[0], q[2], q[1], q[3]) != null


## Index i such that cum[i] <= dist < cum[i+1] (clamped to [0, n-2]).
static func _index_at(cum: PackedFloat32Array, dist: float) -> int:
	var lo := 0
	var hi := cum.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if cum[mid] <= dist:
			lo = mid
		else:
			hi = mid
	return lo


static func _lerp_at(pts: PackedVector2Array, cum: PackedFloat32Array, i: int, dist: float) -> Vector2:
	var span := cum[i + 1] - cum[i]
	var u := 0.0 if span < 0.0001 else clampf((dist - cum[i]) / span, 0.0, 1.0)
	return pts[i].lerp(pts[i + 1], u)


static func _tangent(pts: PackedVector2Array, i: int) -> Vector2:
	var d := pts[i + 1] - pts[i]
	return d.normalized() if d.length_squared() >= 0.0001 else Vector2.RIGHT
