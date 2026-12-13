class_name TrackModel
extends RefCounted

## A loaded track: geometry (spaces, spots, lines, poses) plus style data.
## Built by TrackLibrary from a TrackDocument. Public indices are PLAY indices
## (space 0 = first space after the start line); geometric indices only appear
## in the `geom_*` helpers used by painters.

var id: String = ""
var name: String = ""
var default_laps: int = TrackDocument.DEFAULT_LAPS
var start_heat: int = TrackDocument.DEFAULT_START_HEAT
var start_stress: int = TrackDocument.DEFAULT_START_STRESS
var style: TrackStyle
var ground_theme: String = TrackGround.DEFAULT_THEME
var decorations: Array[TrackDecor.Item] = []
## JSON document (TrackDocument.to_dict: e.g. to send a user track over the network).
var document: Dictionary = {}
## Segmentation result (geometric frontiers and dense centerline samples).
var segmentation: TrackSegmentation
## Geometric index of the start/finish frontier.
var start_geom: int = 0

var _corners: Array[TrackCorner] = []
var _corner_by_id: Dictionary = {} ## play id -> TrackCorner
var _kerbs_by_geom: Dictionary = {} ## geom space -> TrackDocument.KerbSpec
var _flipped_by_geom: PackedByteArray = PackedByteArray()
## Per play space: [race-line pose, outer pose].
var _slot_poses: Array = []
var _space_centers: PackedVector2Array = PackedVector2Array()
var _baked: PackedVector2Array = PackedVector2Array()


## Builds a model from a parsed document; null if segmentation degenerates.
static func from_document(doc: TrackDocument, track_id: String) -> TrackModel:
	if doc == null:
		return null
	var seg := TrackSegmenter.segment(doc.spline, doc.seg_params)
	var n := seg.space_count()
	if n < 2:
		return null
	var model := TrackModel.new()
	model.id = track_id
	model.name = doc.name if not doc.name.is_empty() else track_id
	model.default_laps = doc.default_laps
	model.start_heat = doc.start_heat
	model.start_stress = doc.start_stress
	model.style = doc.style
	model.ground_theme = doc.ground_theme
	model.decorations = doc.decorations
	model.document = doc.to_dict()
	model.segmentation = seg
	model.start_geom = posmod(doc.start_space, n)
	model._baked = doc.spline.baked_points(TrackGeometry.DRAW_BAKE_INTERVAL)
	for k in doc.kerbs:
		if k.space >= 0 and k.space < n:
			model._kerbs_by_geom[k.space] = k
	var corner_specs: Dictionary = {}
	for c in doc.corners:
		if c.space >= 0 and c.space < n:
			corner_specs[c.space] = c
	model._build_flips(corner_specs, doc.flipped_sectors)
	model._build_corners(corner_specs)
	model._build_poses()
	return model


## Number of spaces in one lap.
func space_count() -> int:
	return segmentation.space_count()


## Rules view of this track for a race of `laps` laps.
func to_race_track(laps: int) -> RaceTrack:
	var t := RaceTrack.new()
	t.id = id
	t.name = name
	t.space_count = space_count()
	t.spots.resize(t.space_count)
	t.spots.fill(RaceTrack.DEFAULT_SPOTS)
	for c in _corners:
		t.corners.append(CornerDef.make(c.id, c.number, c.limit))
	t.laps = maxi(1, laps)
	t.start_heat = start_heat
	t.start_stress = start_stress
	t.grid_per_space = TrackGeometry.GRID_PER_SPACE
	return t


## Corners sorted by number (lap order from the start line).
func corners() -> Array[TrackCorner]:
	return _corners


## Corner by play id (CornerDef.id); null if none.
func corner(corner_id: int) -> TrackCorner:
	return _corner_by_id.get(corner_id) as TrackCorner


## World position at the middle of a play space, on the centerline.
func space_center(space: int) -> Vector2:
	return _space_centers[posmod(space, space_count())]


## Continuous car pose: progress may be fractional (lerps toward the next space)
## or negative (start grid); spot may be fractional (lane change).
## The transform's x axis points in the driving direction.
func pose(progress: float, spot: float) -> Transform2D:
	var spot0 := int(floor(spot))
	var a := _pose_at_spot(progress, spot0)
	if is_equal_approx(spot, float(spot0)):
		return Transform2D(a.heading.angle(), a.pos)
	var b := _pose_at_spot(progress, spot0 + 1)
	var u := spot - float(spot0)
	return Transform2D(_blend_heading(a.heading, b.heading, u).angle(), a.pos.lerp(b.pos, u))


## The corner line (exit frontier of the corner's space), inside edge first.
func corner_line(corner_id: int) -> TrackLine:
	return frontier_line(play_to_geom(corner_id) + 1)


## The start/finish line.
func start_line() -> TrackLine:
	return frontier_line(start_geom)


## Edge-to-edge line at a geometric frontier.
func frontier_line(geom_frontier: int) -> TrackLine:
	var fr := segmentation.frontiers[posmod(geom_frontier, space_count())]
	var hw := TrackGeometry.ROAD_HALF_WIDTH
	return TrackLine.new(fr.center + fr.inside_normal * hw, fr.center - fr.inside_normal * hw, fr.tangent)


## World rectangle covering the road.
func bounds() -> Rect2:
	var pts := TrackSegmenter.unique_loop(_baked)
	var rect := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		rect = rect.expand(p)
	return rect.grow(TrackGeometry.ROAD_HALF_WIDTH)


## Centerline polyline for drawing (closed loop, last point near the first).
func baked_points() -> PackedVector2Array:
	return _baked


func play_to_geom(play_space: int) -> int:
	return posmod(play_space + start_geom, space_count())


func geom_to_play(geom_space: int) -> int:
	return posmod(geom_space - start_geom, space_count())


## True if the race line (spot 0) of this geometric space is on the outside.
func geom_race_line_flipped(geom_space: int) -> bool:
	return _flipped_by_geom[posmod(geom_space, space_count())] == 1


## Kerb flags of a geometric space; null if none.
func geom_kerb(geom_space: int) -> TrackDocument.KerbSpec:
	return _kerbs_by_geom.get(geom_space) as TrackDocument.KerbSpec


## True if the frontier entering this geometric space is a corner line.
func geom_frontier_is_corner_line(geom_frontier: int) -> bool:
	return _corner_by_id.has(geom_to_play(geom_frontier - 1))


func _build_flips(corner_specs: Dictionary, flip_keys: Array[int]) -> void:
	var n := space_count()
	var flips: Dictionary = {}
	for k in flip_keys:
		flips[k] = true
	var ordered: Array[int] = []
	for key: int in corner_specs.keys():
		ordered.append(key)
	ordered.sort()
	_flipped_by_geom.resize(n)
	for g in n:
		_flipped_by_geom[g] = 1 if flips.has(_flip_key(g, ordered)) else 0


## Sector key of a geometric space: the corner space preceding its sector
## (sector = spaces c+1 .. next corner, inclusive), or -1 without corners.
func _flip_key(geom_space: int, ordered: Array[int]) -> int:
	if ordered.is_empty():
		return -1
	var n := space_count()
	for i in ordered.size():
		var c := ordered[i]
		var from := posmod(c + 1, n)
		var to := ordered[(i + 1) % ordered.size()]
		if posmod(geom_space - from, n) <= posmod(to - from, n):
			return c
	return ordered[ordered.size() - 1]


func _build_corners(corner_specs: Dictionary) -> void:
	var specs: Array[TrackDocument.CornerSpec] = []
	for spec: TrackDocument.CornerSpec in corner_specs.values():
		specs.append(spec)
	specs.sort_custom(func(x: TrackDocument.CornerSpec, y: TrackDocument.CornerSpec) -> bool:
		return geom_to_play(x.space) < geom_to_play(y.space))
	for spec in specs:
		var c := TrackCorner.new()
		c.id = geom_to_play(spec.space)
		c.number = _corners.size() + 1
		c.limit = spec.limit
		c.geom_space = spec.space
		var fr := segmentation.frontiers[posmod(spec.space + 1, space_count())]
		var lateral := TrackGeometry.ROAD_HALF_WIDTH + TrackGeometry.CORNER_BADGE_GAP
		var side := -1.0 if spec.outside else 1.0
		c.badge_position = fr.center + fr.inside_normal * lateral * side + spec.badge_offset
		_corners.append(c)
		_corner_by_id[c.id] = c


func _build_poses() -> void:
	var n := space_count()
	_space_centers.resize(n)
	for play in n:
		var geom := play_to_geom(play)
		var poses := segmentation.space_slot_poses(geom, TrackGeometry.ROAD_HALF_WIDTH, TrackGeometry.SPOT_INSET)
		var race := TrackSegmentation.SlotPose.new(poses[0].pos, poses[0].heading)
		var outer := TrackSegmentation.SlotPose.new(poses[1].pos, poses[1].heading)
		_space_centers[play] = poses[0].pos.lerp(poses[1].pos, 0.5)
		if geom_race_line_flipped(geom):
			race.pos = poses[1].pos
			outer.pos = poses[0].pos
		if outer.heading.length_squared() > 0.0001:
			outer.pos -= outer.heading.normalized() * TrackGeometry.OUTER_SPOT_ALONG_OFFSET
		_slot_poses.append([race, outer])


func _pose_at_spot(progress: float, spot: int) -> TrackSegmentation.SlotPose:
	var n := space_count()
	var p0 := int(floor(progress))
	var frac := progress - float(p0)
	var a := _slot_pose(posmod(p0, n), spot)
	if is_equal_approx(frac, 0.0):
		return a
	var b := _slot_pose(posmod(p0 + 1, n), spot)
	return TrackSegmentation.SlotPose.new(a.pos.lerp(b.pos, frac), _blend_heading(a.heading, b.heading, frac))


func _slot_pose(play_space: int, spot: int) -> TrackSegmentation.SlotPose:
	var poses: Array = _slot_poses[play_space]
	return poses[clampi(spot, 0, poses.size() - 1)]


static func _blend_heading(a: Vector2, b: Vector2, u: float) -> Vector2:
	var ha := a.normalized() if a.length_squared() >= 0.0001 else Vector2.RIGHT
	var hb := b.normalized() if b.length_squared() >= 0.0001 else ha
	if ha.dot(hb) < 0.0:
		hb = -hb
	var mixed := ha.lerp(hb, u)
	return mixed.normalized() if mixed.length_squared() >= 0.0001 else ha
