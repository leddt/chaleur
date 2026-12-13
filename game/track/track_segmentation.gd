class_name TrackSegmentation
extends RefCounted

## Output of TrackSegmenter.segment: space frontiers and the dense centerline
## samples they were cut from, plus per-space helpers (ported from v1).

## One dense centerline sample.
class Sample:
	extends RefCounted

	var pos: Vector2 = Vector2.ZERO
	var tangent: Vector2 = Vector2.RIGHT
	## Unit normal toward the inside of the loop.
	var inside: Vector2 = Vector2.UP
	## Arc length from the first sample.
	var cum: float = 0.0

	func _init(p_pos: Vector2, p_tangent: Vector2, p_inside: Vector2, p_cum: float) -> void:
		pos = p_pos
		tangent = p_tangent
		inside = p_inside
		cum = p_cum


## Boundary between space i-1 and space i (space i spans frontier i -> i+1).
class Frontier:
	extends RefCounted

	var center: Vector2 = Vector2.ZERO
	var tangent: Vector2 = Vector2.RIGHT
	## Unit normal pointing toward the inside of the loop.
	var inside_normal: Vector2 = Vector2.UP
	## Arc length along the centerline.
	var offset: float = 0.0


## A car pose in world space.
class SlotPose:
	extends RefCounted

	var pos: Vector2 = Vector2.ZERO
	var heading: Vector2 = Vector2.RIGHT

	func _init(p_pos: Vector2, p_heading: Vector2) -> void:
		pos = p_pos
		heading = p_heading


var frontiers: Array[Frontier] = []
var total_length: float = 0.0
## Dense centerline samples (last one duplicates the first, with the full length).
var samples: Array[Sample] = []


func space_count() -> int:
	return frontiers.size()


## Geometric space containing centerline arc length `offset`.
func space_index_at_offset(offset: float) -> int:
	var n := frontiers.size()
	if n == 0 or total_length <= 0.0:
		return -1
	var o := fposmod(offset, total_length)
	for i in n:
		var a := frontiers[i].offset
		var b := frontiers[(i + 1) % n].offset
		if a <= b:
			if o >= a and o < b:
				return i
		elif o >= a or o < b:
			return i
	return n - 1


## Centerline points of one space (entry frontier, inner samples, exit frontier).
func space_centerline_points(space_index: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for s in _space_centerline_samples(space_index):
		out.append(s.pos)
	return out


## Spot poses at mid-arc of a space: [inner (loop interior), outer].
func space_slot_poses(space_index: int, road_half_width: float, spot_inset: float) -> Array[SlotPose]:
	var n := frontiers.size()
	if n < 2:
		return []
	var pts := _space_centerline_samples(space_index)
	if pts.size() < 2:
		return []
	var mid := _interpolate_along_path(pts, 0.5)
	var entry := frontiers[posmod(space_index, n)]
	var inside := mid.inside
	if inside.length_squared() < 0.0001:
		inside = entry.inside_normal
	else:
		inside = inside.normalized()
	# Keep the side coherent with the entry frontier (avoids a mid-lerp flip).
	if inside.dot(entry.inside_normal) < 0.0:
		inside = -inside
	var heading := mid.tangent
	if heading.length_squared() < 0.0001:
		heading = entry.tangent
	else:
		heading = heading.normalized()
	var lateral := road_half_width * spot_inset
	return [
		SlotPose.new(mid.pos + inside * lateral, heading),
		SlotPose.new(mid.pos - inside * lateral, heading),
	]


func _space_centerline_samples(space_index: int) -> Array[Sample]:
	var n := frontiers.size()
	if n < 2 or samples.is_empty():
		return []
	var i0 := posmod(space_index, n)
	var a := frontiers[i0]
	var b := frontiers[(i0 + 1) % n]
	var o0 := a.offset
	var o1 := b.offset
	var out: Array[Sample] = [Sample.new(a.center, a.tangent, a.inside_normal, o0)]
	var n_samp := maxi(samples.size() - 1, 0)
	if o0 <= o1:
		for i in n_samp:
			if samples[i].cum > o0 and samples[i].cum < o1:
				out.append(samples[i])
	else:
		for i in n_samp:
			if samples[i].cum > o0:
				out.append(samples[i])
		for i in n_samp:
			if samples[i].cum < o1:
				out.append(samples[i])
	out.append(Sample.new(b.center, b.tangent, b.inside_normal, o1 if o1 > o0 else o1 + total_length))
	return out


func _interpolate_along_path(pts: Array[Sample], fraction: float) -> Sample:
	var seglens := PackedFloat32Array()
	seglens.resize(pts.size() - 1)
	var total := 0.0
	for i in pts.size() - 1:
		var d := pts[i].pos.distance_to(pts[i + 1].pos)
		seglens[i] = d
		total += d
	if total < 0.0001:
		return pts[0]
	var target := clampf(fraction, 0.0, 1.0) * total
	var acc := 0.0
	for i in seglens.size():
		var seg: float = seglens[i]
		if acc + seg >= target - 0.00001:
			var u := 0.0 if seg < 0.0001 else (target - acc) / seg
			return _lerp_sample(pts[i], pts[i + 1], u)
		acc += seg
	return pts[pts.size() - 1]


func _lerp_sample(a: Sample, b: Sample, u: float) -> Sample:
	var ia := a.inside
	var ib := b.inside
	if ia.length_squared() > 0.0001:
		ia = ia.normalized()
	if ib.length_squared() > 0.0001:
		ib = ib.normalized()
	if ia.dot(ib) < 0.0:
		ib = -ib
	var ta := a.tangent
	var tb := b.tangent
	if ta.length_squared() > 0.0001:
		ta = ta.normalized()
	if tb.length_squared() > 0.0001:
		tb = tb.normalized()
	if ta.dot(tb) < 0.0:
		tb = -tb
	var inside := ia.lerp(ib, u)
	if inside.length_squared() > 0.0001:
		inside = inside.normalized()
	var tangent := ta.lerp(tb, u)
	if tangent.length_squared() > 0.0001:
		tangent = tangent.normalized()
	return Sample.new(a.pos.lerp(b.pos, u), tangent, inside, lerpf(a.cum, b.cum, u))
