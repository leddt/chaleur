class_name TrackSpline
extends RefCounted

## Closed path defined by control points with a cubic Bezier backbone (v1 format).
## Point types share the same Bezier representation; only how handles are
## authored changes (auto / tension / free).

enum PointType {
	AUTO_SMOOTH, ## Tangents fully automatic (Catmull-Rom-equivalent).
	TENSION, ## Symmetric tangents; `tension` scales handle length.
	FREE, ## Independent in/out handles.
}

const DEFAULT_TENSION := 1.0
const MIN_POINTS := 3
## Maps tension=1 to a Catmull-Rom-equivalent handle length (fraction of chord).
const TENSION_TO_HANDLE := 1.0 / 6.0


## One authored control point.
class ControlPoint:
	extends RefCounted

	var position: Vector2 = Vector2.ZERO
	var type: PointType = PointType.AUTO_SMOOTH
	## Handle length scaler for TENSION (1 = natural). Ignored by other types.
	var tension: float = DEFAULT_TENSION
	## Relative handles for FREE points.
	var in_handle: Vector2 = Vector2.ZERO
	var out_handle: Vector2 = Vector2.ZERO


var points: Array[ControlPoint] = []


## Parses the `spline` block of a track document (`{points: [{x, y, type, tension, in, out}]}`).
static func from_dict(data: Dictionary) -> TrackSpline:
	var spline := TrackSpline.new()
	var points_data: Variant = data.get("points", [])
	if not points_data is Array:
		return spline
	for item: Variant in points_data:
		if not item is Dictionary:
			continue
		var entry: Dictionary = item
		var cp := ControlPoint.new()
		cp.position = Vector2(float(entry.get("x", 0.0)), float(entry.get("y", 0.0)))
		cp.type = int(entry.get("type", PointType.AUTO_SMOOTH)) as PointType
		cp.tension = float(entry.get("tension", DEFAULT_TENSION))
		cp.in_handle = _vec2(entry.get("in", null))
		cp.out_handle = _vec2(entry.get("out", null))
		spline.points.append(cp)
	return spline


## v1 default loop for a new track: 4 AUTO_SMOOTH points on an ellipse.
static func make_default_oval(center: Vector2 = Vector2.ZERO, radii: Vector2 = Vector2(420, 260)) -> TrackSpline:
	var spline := TrackSpline.new()
	for offset: Vector2 in [Vector2(0.0, -radii.y), Vector2(radii.x, 0.0), Vector2(0.0, radii.y), Vector2(-radii.x, 0.0)]:
		var cp := ControlPoint.new()
		cp.position = center + offset
		spline.points.append(cp)
	return spline


## The `spline` block of a track document (inverse of from_dict, v1 layout).
func to_dict() -> Dictionary:
	var out: Array = []
	for cp in points:
		out.append({
			"x": cp.position.x, "y": cp.position.y, "type": int(cp.type), "tension": cp.tension,
			"in": [cp.in_handle.x, cp.in_handle.y], "out": [cp.out_handle.x, cp.out_handle.y],
		})
	return {"points": out}


## Length of the closed Bezier control polygon: an upper bound of the curve
## length (used to refuse absurdly long tracks before baking them).
func control_polygon_length() -> float:
	var total := 0.0
	for i in points.size():
		var a := get_point(i).position
		var b := get_point(i + 1).position
		var ha := _resolved_handles(i)
		var hb := _resolved_handles(i + 1)
		total += ha[1].length() + (b + hb[0]).distance_to(a + ha[1]) + hb[0].length()
	return total


func point_count() -> int:
	return points.size()


func get_point(index: int) -> ControlPoint:
	return points[posmod(index, points.size())]


## Builds a Curve2D. Godot 4.7 has no closed Curve2D, so the first point is
## appended again to close the loop.
func to_curve2d() -> Curve2D:
	var curve := Curve2D.new()
	if points.is_empty():
		return curve
	for i in points.size():
		var handles := _resolved_handles(i)
		curve.add_point(get_point(i).position, handles[0], handles[1])
	var first_handles := _resolved_handles(0)
	curve.add_point(get_point(0).position, first_handles[0], Vector2.ZERO)
	return curve


## Samples the closed path as a polyline.
func baked_points(bake_interval: float) -> PackedVector2Array:
	var curve := to_curve2d()
	curve.bake_interval = bake_interval
	return curve.get_baked_points()


## [in, out] handles of a point, relative to its position.
func _resolved_handles(index: int) -> PackedVector2Array:
	var cp := get_point(index)
	match cp.type:
		PointType.FREE:
			return PackedVector2Array([cp.in_handle, cp.out_handle])
		PointType.AUTO_SMOOTH:
			return _tension_handles(index, DEFAULT_TENSION)
		_:
			return _tension_handles(index, cp.tension)


func _tension_handles(index: int, tension: float) -> PackedVector2Array:
	var chord := get_point(index + 1).position - get_point(index - 1).position
	var out_vec := chord * (TENSION_TO_HANDLE * tension)
	return PackedVector2Array([-out_vec, out_vec])


static func _vec2(raw: Variant) -> Vector2:
	if raw is Array and (raw as Array).size() >= 2:
		return Vector2(float(raw[0]), float(raw[1]))
	return Vector2.ZERO
