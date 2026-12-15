extends RefCounted
## Scenery editing geometry (ported from v1 TrackDecor): new items, hit
## tests, selection frames and handles, and the move / scale / rotate /
## resize transforms applied from snapshots taken at drag start.

## Pick margin around the drawn shape.
const HIT_PAD := 1.15
## Distance of the rotate handle above the selection frame (world units).
const ROTATE_HANDLE_GAP := 14.0


static func make_item(type_id: String, position: Vector2, item_seed: int) -> TrackDecor.Item:
	var item := TrackDecor.Item.new()
	item.type = type_id if type_id in TrackDecor.TYPES else TrackDecor.TREE
	item.position = position
	item.rng_seed = maxi(1, item_seed)
	return item


## Why one more [param type_id] item cannot be placed ("" = it can):
## TrackDocGuard caps, so the track stays playable online.
static func place_blocker(items: Array[TrackDecor.Item], type_id: String) -> String:
	if items.size() >= TrackDocGuard.MAX_DECORATIONS:
		return Txt.Editor.DECOR_MAX_REASON % TrackDocGuard.MAX_DECORATIONS
	if type_id == TrackDecor.BLEACHERS:
		var count := items.filter(func(i: TrackDecor.Item) -> bool: return i.type == TrackDecor.BLEACHERS).size()
		if count >= TrackDocGuard.MAX_BLEACHERS:
			return Txt.Editor.BLEACHERS_MAX_REASON % TrackDocGuard.MAX_BLEACHERS
	return ""


static func copy(item: TrackDecor.Item) -> TrackDecor.Item:
	var c := TrackDecor.Item.new()
	c.type = item.type
	c.position = item.position
	c.rng_seed = item.rng_seed
	c.rotation = item.rotation
	c.scale = item.scale
	c.size = item.size
	return c


static func uses_free_size(item: TrackDecor.Item) -> bool:
	return item.type == TrackDecor.BLEACHERS


## Radius of the drawn shape (local units).
static func shape_radius(item: TrackDecor.Item) -> float:
	match item.type:
		TrackDecor.ROCK:
			return TrackDecor.rock_shape(item).radius
		TrackDecor.BLEACHERS:
			return maxf(item.size.x, item.size.y) * 0.5
		_:
			return TrackDecor.tree_shape(item).canopy_radius


## Half extents of the selection frame (local units).
static func extents(item: TrackDecor.Item) -> Vector2:
	if uses_free_size(item):
		return item.size * 0.5
	var r := shape_radius(item) * HIT_PAD
	return Vector2(r, r)


## Frame corners in world space: NW, NE, SE, SW.
static func corners(item: TrackDecor.Item) -> PackedVector2Array:
	var h := extents(item)
	var xf := item.xform()
	return PackedVector2Array([xf * Vector2(-h.x, -h.y), xf * Vector2(h.x, -h.y), xf * Vector2(h.x, h.y), xf * Vector2(-h.x, h.y)])


## Middles of the frame edges in world space: N, E, S, W.
static func edge_mids(item: TrackDecor.Item) -> PackedVector2Array:
	var c := corners(item)
	return PackedVector2Array([c[0].lerp(c[1], 0.5), c[1].lerp(c[2], 0.5), c[2].lerp(c[3], 0.5), c[3].lerp(c[0], 0.5)])


static func rotate_handle(item: TrackDecor.Item) -> Vector2:
	return item.xform() * Vector2(0.0, -extents(item).y - ROTATE_HANDLE_GAP / maxf(item.scale, 0.01))


## Topmost item under [param world], or -1.
static func hit_index(items: Array[TrackDecor.Item], world: Vector2) -> int:
	for i in range(items.size() - 1, -1, -1):
		var item := items[i]
		var local := item.xform().affine_inverse() * world
		if uses_free_size(item):
			var h := extents(item)
			if absf(local.x) <= h.x * HIT_PAD and absf(local.y) <= h.y * HIT_PAD:
				return i
		elif local.length() <= shape_radius(item) * HIT_PAD:
			return i
	return -1


## World AABB of the selection frames of [param indices].
static func group_rect(items: Array[TrackDecor.Item], indices: Array[int]) -> Rect2:
	var rect := Rect2()
	var first := true
	for i in indices:
		if i < 0 or i >= items.size():
			continue
		for p in corners(items[i]):
			rect = Rect2(p, Vector2.ZERO) if first else rect.expand(p)
			first = false
	return rect


static func group_rotate_handle(rect: Rect2) -> Vector2:
	return Vector2(rect.get_center().x, rect.position.y - ROTATE_HANDLE_GAP)


# --- Transforms from snapshots ([{index, item}]) ----------------------------------

static func apply_move(items: Array[TrackDecor.Item], snaps: Array[Dictionary], delta: Vector2) -> void:
	for s in snaps:
		var start: TrackDecor.Item = s["item"]
		items[int(s["index"])].position = start.position + delta


static func apply_scale(items: Array[TrackDecor.Item], snaps: Array[Dictionary], pivot: Vector2, ratio: float) -> void:
	for s in snaps:
		var start: TrackDecor.Item = s["item"]
		var item := items[int(s["index"])]
		item.position = pivot + (start.position - pivot) * ratio
		if uses_free_size(start):
			item.size = TrackDecor.clamp_bleacher_size(start.size * ratio)
		else:
			item.scale = clampf(start.scale * ratio, TrackDecor.MIN_SCALE, TrackDecor.MAX_SCALE)


static func apply_rotate(items: Array[TrackDecor.Item], snaps: Array[Dictionary], pivot: Vector2, angle: float) -> void:
	for s in snaps:
		var start: TrackDecor.Item = s["item"]
		var item := items[int(s["index"])]
		item.position = pivot + (start.position - pivot).rotated(angle)
		item.rotation = start.rotation + angle


## Width × depth resize of one bleacher; the opposite edge stays put.
## [param handle]: "n", "ne", "e", "se", "s", "sw", "w" or "nw".
static func apply_resize(item: TrackDecor.Item, start: TrackDecor.Item, handle: String, world: Vector2) -> void:
	var local := (world - start.position).rotated(-start.rotation)
	var lo := -start.size * 0.5
	var hi := start.size * 0.5
	if handle.contains("w"):
		lo.x = minf(local.x, hi.x - TrackDecor.BLEACHER_MIN_WIDTH)
	if handle.contains("e"):
		hi.x = maxf(local.x, lo.x + TrackDecor.BLEACHER_MIN_WIDTH)
	if handle.contains("n"):
		lo.y = minf(local.y, hi.y - TrackDecor.BLEACHER_TIER_DEPTH)
	if handle.contains("s"):
		hi.y = maxf(local.y, lo.y + TrackDecor.BLEACHER_TIER_DEPTH)
	var new_size := TrackDecor.clamp_bleacher_size(hi - lo)
	if handle.contains("w"):
		lo.x = hi.x - new_size.x
	elif handle.contains("e"):
		hi.x = lo.x + new_size.x
	if handle.contains("n"):
		lo.y = hi.y - new_size.y
	elif handle.contains("s"):
		hi.y = lo.y + new_size.y
	item.size = new_size
	item.position = start.position + ((lo + hi) * 0.5).rotated(start.rotation)
