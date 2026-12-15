class_name TrackSegmenter
extends RefCounted

## Cuts a closed TrackSpline into spaces ("frontiers" between consecutive spaces).
## Ported from v1 without numerical changes: space positions, and therefore the
## rules view of every shipped track, depend on this exact maths and on Godot's
## Curve2D baking. Golden tests pin the results.

enum Algorithm {
	CENTER_UNIFORM, ## Equal arc length on the centerline.
	INNER_UNIFORM, ## Equal arc length on the inner (race line) offset.
	ADAPTIVE_INNER, ## Local step so the inner arc stays >= car_length.
}


## Segmentation inputs. Only algorithm/lengths/count come from the document.
class Params:
	extends RefCounted

	var algorithm: Algorithm = Algorithm.INNER_UNIFORM
	var road_half_width: float = TrackGeometry.ROAD_HALF_WIDTH
	## Minimum inner arc length per space (car footprint along the race line).
	var car_length: float = TrackGeometry.DEFAULT_CAR_LENGTH
	## Spot distance from the centerline as a fraction of road_half_width.
	var spot_inset: float = TrackGeometry.SPOT_INSET
	var bake_interval: float = TrackGeometry.SEGMENT_BAKE_INTERVAL
	## If > 0, preferred straight step (else car_length).
	var target_space_len: float = 0.0
	## If > 0, exactly this many spaces (clamped to min/max).
	var forced_space_count: int = 0
	var min_spaces: int = TrackGeometry.MIN_SPACES
	var max_spaces: int = TrackGeometry.MAX_SPACES


## Segments `spline` into spaces. Returns an empty Result for degenerate input.
static func segment(spline: TrackSpline, params: Params = null) -> TrackSegmentation:
	var p := params if params != null else Params.new()
	var result := TrackSegmentation.new()
	if spline == null or spline.point_count() < TrackSpline.MIN_POINTS:
		return result
	var samples := _build_samples(spline, p)
	if samples.size() < 3:
		return result
	result.total_length = samples[samples.size() - 1].cum
	if result.total_length < 1.0:
		return result
	var offsets: PackedFloat32Array
	match p.algorithm:
		Algorithm.CENTER_UNIFORM:
			offsets = _offsets_center_uniform(result.total_length, p)
		Algorithm.ADAPTIVE_INNER:
			offsets = _offsets_adaptive_inner(samples, result.total_length, p)
		_:
			offsets = _offsets_inner_uniform(samples, result.total_length, p)
	for i in offsets.size():
		result.frontiers.append(_frontier_at(samples, float(offsets[i])))
	result.samples = samples
	return result


## Dense centerline samples with cumulative length, tangent and inside normal.
static func _build_samples(spline: TrackSpline, p: Params) -> Array[TrackSegmentation.Sample]:
	var pts := unique_loop(spline.baked_points(p.bake_interval))
	var n := pts.size()
	if n < 3:
		return []
	# Winding decides "inside" once for the whole loop (Godot Y-down: positive
	# shoelace = clockwise, interior on the left of the forward tangent).
	var shoelace := 0.0
	for i in n:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		shoelace += a.x * b.y - b.x * a.y
	var inside_from_left := 1.0 if shoelace > 0.0 else -1.0
	var samples: Array[TrackSegmentation.Sample] = []
	var cum := 0.0
	for i in n:
		var prev: Vector2 = pts[(i - 1 + n) % n]
		var curr: Vector2 = pts[i]
		var next: Vector2 = pts[(i + 1) % n]
		if i > 0:
			cum += curr.distance_to(pts[i - 1])
		var tangent := next - prev
		if tangent.length_squared() < 0.0001:
			tangent = next - curr
		if tangent.length_squared() < 0.0001:
			tangent = Vector2.RIGHT
		else:
			tangent = tangent.normalized()
		var left := Vector2(-tangent.y, tangent.x)
		var inside := (left * inside_from_left).normalized()
		# Keep continuity if a cusp reverses left momentarily.
		if i > 0 and inside.dot(samples[i - 1].inside) < 0.0:
			inside = -inside
		samples.append(TrackSegmentation.Sample.new(curr, tangent, inside, cum))
	# Closing sample: first point again, at the full loop length.
	var close_len := pts[0].distance_to(pts[n - 1])
	samples.append(TrackSegmentation.Sample.new(pts[0], samples[0].tangent, samples[0].inside, cum + close_len))
	return samples


## Baked points without near-duplicates and without the closing duplicate.
static func unique_loop(baked: PackedVector2Array) -> PackedVector2Array:
	var pts := PackedVector2Array()
	if baked.is_empty():
		return pts
	pts.append(baked[0])
	for i in range(1, baked.size()):
		if baked[i].distance_squared_to(pts[pts.size() - 1]) > 0.25:
			pts.append(baked[i])
	if pts.size() >= 2 and pts[0].distance_squared_to(pts[pts.size() - 1]) <= 0.25:
		pts.resize(pts.size() - 1)
	return pts


static func _space_count_for_length(total: float, step: float, p: Params) -> int:
	if p.forced_space_count > 0:
		return clampi(p.forced_space_count, p.min_spaces, p.max_spaces)
	var raw := int(round(total / maxf(step, 1.0)))
	return clampi(raw, p.min_spaces, p.max_spaces)


static func _offsets_center_uniform(total: float, p: Params) -> PackedFloat32Array:
	var step := p.target_space_len if p.target_space_len > 0.0 else p.car_length
	var count := _space_count_for_length(total, step, p)
	var actual := total / float(count)
	var offsets := PackedFloat32Array()
	offsets.resize(count)
	for i in count:
		offsets[i] = actual * float(i)
	return offsets


static func _offsets_inner_uniform(samples: Array[TrackSegmentation.Sample], total: float, p: Params) -> PackedFloat32Array:
	var inset := p.road_half_width * p.spot_inset
	# Cumulative length along the inner offset polyline.
	var inner_cum := PackedFloat32Array()
	var n := samples.size() - 1
	inner_cum.resize(n + 1)
	inner_cum[0] = 0.0
	for i in range(1, n + 1):
		var a: Vector2 = samples[i - 1].pos + samples[i - 1].inside * inset
		var b: Vector2 = samples[i].pos + samples[i].inside * inset
		inner_cum[i] = inner_cum[i - 1] + a.distance_to(b)
	var inner_total := float(inner_cum[n])
	if inner_total < 1.0:
		return _offsets_center_uniform(total, p)
	var count := _space_count_for_length(inner_total, p.car_length, p)
	var inner_step := inner_total / float(count)
	var offsets := PackedFloat32Array()
	offsets.resize(count)
	for i in count:
		offsets[i] = _center_offset_for_inner(samples, inner_cum, inner_step * float(i), total)
	return offsets


static func _center_offset_for_inner(
	samples: Array[TrackSegmentation.Sample],
	inner_cum: PackedFloat32Array,
	target_inner: float,
	center_total: float
) -> float:
	var n := inner_cum.size() - 1
	var t := fposmod(target_inner, float(inner_cum[n]))
	var seg := 0
	while seg < n - 1 and inner_cum[seg + 1] < t:
		seg += 1
	var seg_len := float(inner_cum[seg + 1] - inner_cum[seg])
	var u := 0.0 if seg_len < 0.0001 else (t - float(inner_cum[seg])) / seg_len
	return clampf(lerpf(samples[seg].cum, samples[seg + 1].cum, u), 0.0, center_total - 0.0001)


static func _offsets_adaptive_inner(samples: Array[TrackSegmentation.Sample], total: float, p: Params) -> PackedFloat32Array:
	var forced_count := (
		clampi(p.forced_space_count, p.min_spaces, p.max_spaces) if p.forced_space_count > 0 else 0
	)
	var offsets: Array[float] = [0.0]
	var s := 0.0
	var guard := 0
	while guard < p.max_spaces * 2:
		guard += 1
		if forced_count > 0 and offsets.size() >= forced_count:
			break
		var step := _adaptive_step_at(samples, s, total, p)
		if forced_count <= 0 and s + step >= total - p.car_length * 0.35:
			break
		s += step
		if s >= total - 0.001:
			break
		offsets.append(s)
		if forced_count <= 0 and offsets.size() >= p.max_spaces:
			break
	if offsets.size() < p.min_spaces:
		return _offsets_inner_uniform(samples, total, p)
	var last := offsets[offsets.size() - 1]
	if last <= 0.0001:
		return _offsets_inner_uniform(samples, total, p)
	# Normalize the adaptive steps to a unit shape, resampled for a forced count.
	var shape: Array[float] = []
	shape.resize(offsets.size())
	for i in offsets.size():
		shape[i] = offsets[i] / last
	var count := forced_count if forced_count > 0 else offsets.size()
	var densified: Array[float] = []
	densified.resize(count)
	if count == shape.size():
		for i in count:
			densified[i] = shape[i]
	else:
		for i in count:
			var t := float(i) / float(count) * float(shape.size() - 1)
			var i0 := int(floor(t))
			var i1 := mini(i0 + 1, shape.size() - 1)
			densified[i] = lerpf(shape[i0], shape[i1], t - float(i0))
	# Blend 65 % adaptive / 35 % uniform.
	var ring_step := total / float(count)
	var out := PackedFloat32Array()
	out.resize(count)
	for i in count:
		var adaptive_pos := densified[i] * (total - ring_step)
		var uniform_pos := ring_step * float(i)
		out[i] = lerpf(uniform_pos, adaptive_pos, 0.65)
	return out


static func _adaptive_step_at(samples: Array[TrackSegmentation.Sample], s: float, total: float, p: Params) -> float:
	var tangent := _sample_at(samples, s).tangent
	# Look ahead a bit to estimate curvature.
	var ahead_s := minf(s + maxf(p.car_length, 8.0), total - 0.001)
	var t2 := _sample_at(samples, ahead_s).tangent
	var ds := maxf(ahead_s - s, 0.001)
	var kappa := absf(tangent.angle_to(t2)) / ds
	var radius := 1.0 / maxf(kappa, 0.00005)
	var inset := p.road_half_width * p.spot_inset
	var radius_in := maxf(radius - inset, inset * 0.5)
	var need := p.car_length * (radius / radius_in)
	var straight := p.target_space_len if p.target_space_len > 0.0 else p.car_length
	return clampf(need, straight * 0.75, straight * 3.5)


static func _frontier_at(samples: Array[TrackSegmentation.Sample], offset: float) -> TrackSegmentation.Frontier:
	var s := _sample_at(samples, offset)
	var fr := TrackSegmentation.Frontier.new()
	fr.center = s.pos
	fr.tangent = s.tangent
	fr.inside_normal = s.inside
	fr.offset = offset
	return fr


static func _sample_at(samples: Array[TrackSegmentation.Sample], offset: float) -> TrackSegmentation.Sample:
	var total := samples[samples.size() - 1].cum
	var o := fposmod(offset, total)
	var lo := 0
	var hi := samples.size() - 1
	while lo + 1 < hi:
		var mid := (lo + hi) >> 1
		if samples[mid].cum <= o:
			lo = mid
		else:
			hi = mid
	var c0 := samples[lo].cum
	var c1 := samples[hi].cum
	var u := 0.0 if c1 - c0 < 0.0001 else (o - c0) / (c1 - c0)
	var t0 := samples[lo].tangent
	var i0 := samples[lo].inside
	var i1 := samples[hi].inside
	if i0.dot(i1) < 0.0:
		i1 = -i1
	var tangent := t0.lerp(samples[hi].tangent, u)
	if tangent.length_squared() < 0.0001:
		tangent = t0
	else:
		tangent = tangent.normalized()
	var inside := i0.lerp(i1, u)
	if inside.length_squared() < 0.0001:
		inside = i0
	else:
		inside = inside.normalized()
	return TrackSegmentation.Sample.new(samples[lo].pos.lerp(samples[hi].pos, u), tangent, inside, o)
