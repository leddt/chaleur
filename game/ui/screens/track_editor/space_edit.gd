extends RefCounted
## Spaces, corners, kerbs, start line and sectors of a TrackDocument (v1
## editor semantics, GEOMETRIC space indices): pure helpers on the document
## and its segmentation.

const DEFAULT_LIMIT := 4


# --- Spatial queries -----------------------------------------------------------

## Geometric space under [param world] (on the road), or -1.
static func space_at(seg: TrackSegmentation, world: Vector2) -> int:
	if seg == null or seg.space_count() < 2:
		return -1
	var best := -1
	var best_d := INF
	for i in seg.samples.size():
		var d := world.distance_squared_to(seg.samples[i].pos)
		if d < best_d:
			best_d = d
			best = i
	if best < 0 or sqrt(best_d) > TrackGeometry.ROAD_HALF_WIDTH + 4.0:
		return -1
	return seg.space_index_at_offset(seg.samples[best].cum)


## Road quads (4 points each) covering one geometric space.
static func space_quads(seg: TrackSegmentation, space: int) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var n := seg.space_count()
	if n < 2:
		return out
	var a := seg.frontiers[posmod(space, n)]
	var b := seg.frontiers[posmod(space + 1, n)]
	var hw := TrackGeometry.ROAD_HALF_WIDTH
	var rails: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]
	_rail_point(rails, a.center, a.inside_normal, hw)
	for s in seg.samples:
		var inside := s.cum > a.offset and s.cum < b.offset if a.offset <= b.offset \
				else (s.cum > a.offset or s.cum < b.offset)
		if inside:
			_rail_point(rails, s.pos, s.inside, hw)
	_rail_point(rails, b.center, b.inside_normal, hw)
	for i in rails[0].size() - 1:
		out.append(PackedVector2Array([rails[0][i], rails[0][i + 1], rails[1][i + 1], rails[1][i]]))
	return out


## 1-based number shown for a geometric space (space 1 = just after the start line).
static func display_number(doc: TrackDocument, n: int, space: int) -> int:
	return posmod(space - doc.start_space, maxi(n, 1)) + 1


# --- Start line ------------------------------------------------------------------

## Puts the start line on the exit of [param space] (v1 "Définir comme case départ").
static func set_start_after(doc: TrackDocument, n: int, space: int) -> void:
	doc.start_space = posmod(space + 1, n)


static func is_start_after(doc: TrackDocument, n: int, space: int) -> bool:
	return n > 0 and posmod(doc.start_space, n) == posmod(space + 1, n)


# --- Corners ---------------------------------------------------------------------

static func corner_at(doc: TrackDocument, space: int) -> TrackDocument.CornerSpec:
	for c in doc.corners:
		if c.space == space:
			return c
	return null


## Adds a corner on the exit of [param space], or removes it (and its sector flip).
static func toggle_corner(doc: TrackDocument, space: int, limit: int = DEFAULT_LIMIT) -> void:
	var c := corner_at(doc, space)
	if c != null:
		doc.corners.erase(c)
		doc.flipped_sectors.erase(space)
		return
	c = TrackDocument.CornerSpec.new()
	c.space = space
	c.limit = clampi(limit, TrackValidator.MIN_CORNER_LIMIT, TrackValidator.MAX_CORNER_LIMIT)
	c.outside = true
	doc.corners.append(c)


## Badge on the other side of the road (the authored nudge is reset).
static func flip_corner_side(c: TrackDocument.CornerSpec) -> void:
	c.outside = not c.outside
	c.badge_offset = Vector2.ZERO


# --- Kerbs -----------------------------------------------------------------------

static func kerb_at(doc: TrackDocument, space: int) -> TrackDocument.KerbSpec:
	for k in doc.kerbs:
		if k.space == space:
			return k
	return null


static func set_kerb(doc: TrackDocument, space: int, inside: bool, outside: bool) -> void:
	var k := kerb_at(doc, space)
	if not inside and not outside:
		if k != null:
			doc.kerbs.erase(k)
		return
	if k == null:
		k = TrackDocument.KerbSpec.new()
		k.space = space
		doc.kerbs.append(k)
	k.inside = inside
	k.outside = outside


# --- Sectors ---------------------------------------------------------------------

## Corner spaces inside the lap, ascending.
static func corner_spaces(doc: TrackDocument, n: int) -> Array[int]:
	var out: Array[int] = []
	for c in doc.corners:
		if c.space >= 0 and c.space < n and not c.space in out:
			out.append(c.space)
	out.sort()
	return out


## Stretches between consecutive corners: [{from, to, key}] (inclusive, may
## wrap); key = the corner before the sector (-1 without corners).
static func sectors(doc: TrackDocument, n: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if n < 1:
		return out
	var corners := corner_spaces(doc, n)
	if corners.is_empty():
		out.append({"from": posmod(doc.start_space, n), "to": posmod(doc.start_space - 1, n), "key": -1})
		return out
	for i in corners.size():
		var next := corners[(i + 1) % corners.size()]
		out.append({"from": posmod(corners[i] + 1, n), "to": next, "key": corners[i]})
	return out


static func sector_length(sector: Dictionary, n: int) -> int:
	return posmod(int(sector["to"]) - int(sector["from"]), n) + 1


static func sector_has(sector: Dictionary, n: int, space: int) -> bool:
	var from := int(sector["from"])
	return posmod(space - from, n) <= posmod(int(sector["to"]) - from, n)


static func sector_index_at(doc: TrackDocument, n: int, space: int) -> int:
	var list := sectors(doc, n)
	for i in list.size():
		if sector_has(list[i], n, space):
			return i
	return -1


static func is_flipped(doc: TrackDocument, key: int) -> bool:
	return key in doc.flipped_sectors


## Race line of the sector with [param key] on the other side.
static func toggle_flip(doc: TrackDocument, key: int) -> void:
	if key in doc.flipped_sectors:
		doc.flipped_sectors.erase(key)
	else:
		doc.flipped_sectors.append(key)


static func _rail_point(rails: Array[PackedVector2Array], pos: Vector2, inside: Vector2, hw: float) -> void:
	rails[0].append(pos + inside * hw)
	rails[1].append(pos - inside * hw)
