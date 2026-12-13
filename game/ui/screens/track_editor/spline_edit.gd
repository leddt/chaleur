extends RefCounted
## Editing operations on a TrackSpline (ported from v1 TrackSpline): point
## types, handles, tension, insert on the curve, remove. Static helpers: the
## track module keeps only the data and the maths races depend on.

const MIN_TENSION := 0.05
const MAX_TENSION := 3.0


## [in, out] handles of point [param i], relative to its position.
static func handles(spline: TrackSpline, i: int) -> PackedVector2Array:
	var cp := spline.get_point(i)
	match cp.type:
		TrackSpline.PointType.FREE:
			return PackedVector2Array([cp.in_handle, cp.out_handle])
		TrackSpline.PointType.AUTO_SMOOTH:
			return _tension_handles(spline, i, TrackSpline.DEFAULT_TENSION)
		_:
			return _tension_handles(spline, i, cp.tension)


static func out_handle_world(spline: TrackSpline, i: int) -> Vector2:
	return spline.get_point(i).position + handles(spline, i)[1]


static func in_handle_world(spline: TrackSpline, i: int) -> Vector2:
	return spline.get_point(i).position + handles(spline, i)[0]


## Changes the type of point [param i], baking or recovering handles so the
## curve keeps its shape.
static func set_type(spline: TrackSpline, i: int, new_type: TrackSpline.PointType) -> void:
	var cp := spline.get_point(i)
	if cp.type == new_type:
		return
	var h := handles(spline, i)
	match new_type:
		TrackSpline.PointType.FREE:
			cp.in_handle = h[0]
			cp.out_handle = h[1]
		TrackSpline.PointType.TENSION:
			cp.tension = _tension_for_length(spline, i, h[1].length())
	cp.type = new_type


## AUTO → TENSION → FREE → AUTO (double click in v1).
static func next_type(t: TrackSpline.PointType) -> TrackSpline.PointType:
	match t:
		TrackSpline.PointType.AUTO_SMOOTH:
			return TrackSpline.PointType.TENSION
		TrackSpline.PointType.TENSION:
			return TrackSpline.PointType.FREE
		_:
			return TrackSpline.PointType.AUTO_SMOOTH


static func set_tension(spline: TrackSpline, i: int, tension: float) -> void:
	var cp := spline.get_point(i)
	if cp.type == TrackSpline.PointType.TENSION:
		cp.tension = clampf(tension, MIN_TENSION, MAX_TENSION)


## Tension implied by dragging a handle tip of a TENSION point to [param world].
static func tension_from_handle(spline: TrackSpline, i: int, world: Vector2) -> float:
	var cp := spline.get_point(i)
	var chord := _chord(spline, i)
	if chord.length() < 0.001:
		return cp.tension
	return _tension_for_length(spline, i, absf((world - cp.position).dot(chord.normalized())))


static func set_out_handle_world(spline: TrackSpline, i: int, world: Vector2) -> void:
	var cp := spline.get_point(i)
	if cp.type == TrackSpline.PointType.FREE:
		cp.out_handle = world - cp.position


static func set_in_handle_world(spline: TrackSpline, i: int, world: Vector2) -> void:
	var cp := spline.get_point(i)
	if cp.type == TrackSpline.PointType.FREE:
		cp.in_handle = world - cp.position


## Index of the closest control point within [param max_dist], or -1.
static func nearest_point(spline: TrackSpline, world: Vector2, max_dist: float) -> int:
	var best := -1
	var best_d := max_dist * max_dist
	for i in spline.point_count():
		var d := world.distance_squared_to(spline.get_point(i).position)
		if d <= best_d:
			best_d = d
			best = i
	return best


## Distance from [param world] to the curve.
static func distance_to_curve(spline: TrackSpline, world: Vector2) -> float:
	if spline.point_count() == 0:
		return INF
	return world.distance_to(spline.to_curve2d().get_closest_point(world))


## Inserts an AUTO point on the curve near [param world]; returns its index (-1 if empty).
static func insert_near(spline: TrackSpline, world: Vector2) -> int:
	if spline.points.is_empty():
		return -1
	var curve := spline.to_curve2d()
	var cp := TrackSpline.ControlPoint.new()
	cp.position = curve.get_closest_point(world)
	var at := _segment_at_offset(spline, curve, curve.get_closest_offset(world)) + 1
	if at >= spline.points.size():
		spline.points.append(cp)
		return spline.points.size() - 1
	spline.points.insert(at, cp)
	return at


## Removes point [param i]; false below TrackSpline.MIN_POINTS.
static func remove(spline: TrackSpline, i: int) -> bool:
	if spline.points.size() <= TrackSpline.MIN_POINTS:
		return false
	spline.points.remove_at(posmod(i, spline.points.size()))
	return true


static func _tension_handles(spline: TrackSpline, i: int, tension: float) -> PackedVector2Array:
	var out_vec := _chord(spline, i) * (TrackSpline.TENSION_TO_HANDLE * tension)
	return PackedVector2Array([-out_vec, out_vec])


static func _chord(spline: TrackSpline, i: int) -> Vector2:
	return spline.get_point(i + 1).position - spline.get_point(i - 1).position


static func _tension_for_length(spline: TrackSpline, i: int, handle_len: float) -> float:
	var natural := _chord(spline, i).length() * TrackSpline.TENSION_TO_HANDLE
	if natural < 0.001:
		return TrackSpline.DEFAULT_TENSION
	return clampf(handle_len / natural, MIN_TENSION, MAX_TENSION)


## Which segment [i → i+1] (wrapping) contains the baked [param offset].
static func _segment_at_offset(spline: TrackSpline, curve: Curve2D, offset: float) -> int:
	var n := spline.points.size()
	if n <= 1:
		return 0
	var total := curve.get_baked_length()
	var o := clampf(offset, 0.0, total)
	var starts := PackedFloat32Array()
	starts.resize(n)
	for i in n:
		starts[i] = 0.0 if i == 0 else curve.get_closest_offset(spline.get_point(i).position)
	for i in n:
		var end: float = total if i == n - 1 else starts[i + 1]
		if o >= starts[i] and o <= end:
			return i
	return n - 1
