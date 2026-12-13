class_name TrackDecor
extends RefCounted

## Procedural scenery items from the document `decorations` array:
## `{type, position:[x,y], seed, rotation, scale, size?}`. Pure data: every shape
## parameter derives from the item seed with the exact v1 RNG sequence, so a
## track looks the same as in v1. Drawing lives in presentation/board.

const TREE := "tree"
const ROCK := "rock"
const BLEACHERS := "bleachers"
const TYPES: Array[String] = [TREE, ROCK, BLEACHERS]

const MIN_SCALE := 0.25
const MAX_SCALE := 3.0
## Bleachers: fixed depth per tier and size limits (world units).
const BLEACHER_TIER_DEPTH := 7.0
const BLEACHER_MIN_WIDTH := 28.0
const BLEACHER_MAX_WIDTH := 480.0
const BLEACHER_MIN_TIERS := 1
const BLEACHER_MAX_TIERS := 14
const BLEACHER_DEFAULT_SIZE := Vector2(84.0, 21.0)


## One placed decoration.
class Item:
	extends RefCounted

	var type: String = TREE
	var position: Vector2 = Vector2.ZERO
	## Drives every procedural shape parameter (document key `seed`).
	var rng_seed: int = 0
	var rotation: float = 0.0
	## Uniform scale (trees, rocks); always 1 for bleachers.
	var scale: float = 1.0
	## Bleachers footprint (width, depth); unused by other types.
	var size: Vector2 = BLEACHER_DEFAULT_SIZE

	## Local -> world transform of the item.
	func xform() -> Transform2D:
		return Transform2D(rotation, Vector2(scale, scale), 0.0, position)

	func _rng() -> RandomNumberGenerator:
		var rng := RandomNumberGenerator.new()
		rng.seed = rng_seed if rng_seed != 0 else 1
		return rng


## One canopy blob of a tree (local units).
class Blob:
	extends RefCounted

	var angle: float
	var dist: float
	var radius: float
	var light: float
	var dark: float
	var phase: float


class TreeShape:
	extends RefCounted

	var canopy_radius: float
	var blobs: Array[Blob] = []
	var trunk_tint: float
	var highlight_angle: float


class RockShape:
	extends RefCounted

	var radius: float
	var rotation: float
	var radii: PackedFloat32Array
	var base_dark: float
	var face_light: float
	var facet_start: int


class Spectator:
	extends RefCounted

	var pos: Vector2
	var radius: float
	var shade: float
	var phase: float
	var bob: float


class BleacherShape:
	extends RefCounted

	var tiers: int
	var width: float
	var depth: float
	var base_tint: float
	var tier_shades: PackedFloat32Array
	var spectators: Array[Spectator] = []


## Parses the `decorations` array (invalid entries are skipped).
static func from_document(data: Dictionary) -> Array[Item]:
	var out: Array[Item] = []
	var raw: Variant = data.get("decorations", [])
	if not raw is Array:
		return out
	for entry: Variant in raw:
		var item := parse_item(entry)
		if item != null:
			out.append(item)
	return out


## The `decorations` array of a document (v1 layout: `size` only for bleachers).
static func to_document(items: Array[Item]) -> Array:
	var out: Array = []
	for item in items:
		var entry := {
			"type": item.type, "position": [item.position.x, item.position.y],
			"seed": item.rng_seed, "rotation": item.rotation, "scale": item.scale,
		}
		if item.type == BLEACHERS:
			entry["size"] = [item.size.x, item.size.y]
		out.append(entry)
	return out


## Parses one entry; null if it has no valid position.
static func parse_item(raw: Variant) -> Item:
	if not raw is Dictionary:
		return null
	var entry: Dictionary = raw
	var pos_v: Variant = entry.get("position", null)
	if not (pos_v is Array and (pos_v as Array).size() >= 2):
		return null
	var item := Item.new()
	var type_id := str(entry.get("type", TREE)).strip_edges().to_lower()
	item.type = type_id if type_id in TYPES else TREE
	# Kept inside the map (TrackDocGuard bounds: the track can be sent online).
	var m := TrackDocGuard.MAX_COORD
	item.position = Vector2(clampf(float(pos_v[0]), -m, m), clampf(float(pos_v[1]), -m, m))
	item.rng_seed = int(entry.get("seed", 0))
	item.rotation = float(entry.get("rotation", 0.0))
	item.scale = clampf(float(entry.get("scale", 1.0)), MIN_SCALE, MAX_SCALE)
	if item.type == BLEACHERS:
		item.scale = 1.0
		item.size = clamp_bleacher_size(_parse_size(entry.get("size", null)))
	return item


## Width clamped, depth snapped to whole tiers.
static func clamp_bleacher_size(size: Vector2) -> Vector2:
	var w := clampf(size.x, BLEACHER_MIN_WIDTH, BLEACHER_MAX_WIDTH)
	return Vector2(w, float(bleacher_tier_count(size)) * BLEACHER_TIER_DEPTH)


static func bleacher_tier_count(size: Vector2) -> int:
	return clampi(int(round(size.y / BLEACHER_TIER_DEPTH)), BLEACHER_MIN_TIERS, BLEACHER_MAX_TIERS)


static func tree_shape(item: Item) -> TreeShape:
	var rng := item._rng()
	var shape := TreeShape.new()
	shape.canopy_radius = rng.randf_range(14.0, 22.0)
	var blob_count := rng.randi_range(4, 6)
	for _i in blob_count:
		var b := Blob.new()
		b.angle = rng.randf() * TAU
		b.dist = rng.randf_range(0.0, shape.canopy_radius * 0.45)
		b.radius = shape.canopy_radius * rng.randf_range(0.42, 0.72)
		b.light = rng.randf_range(-0.08, 0.18)
		b.dark = rng.randf_range(0.0, 0.22)
		b.phase = rng.randf() * TAU
		shape.blobs.append(b)
	shape.trunk_tint = rng.randf_range(-0.05, 0.08)
	shape.highlight_angle = rng.randf() * TAU
	return shape


static func rock_shape(item: Item) -> RockShape:
	var rng := item._rng()
	var shape := RockShape.new()
	shape.radius = rng.randf_range(11.0, 18.0)
	var n := rng.randi_range(5, 8)
	shape.rotation = rng.randf() * TAU
	for _i in n:
		shape.radii.append(shape.radius * rng.randf_range(0.62, 1.08))
	shape.base_dark = rng.randf_range(0.05, 0.25)
	shape.face_light = rng.randf_range(0.04, 0.14)
	shape.facet_start = rng.randi_range(0, maxi(n - 1, 0))
	return shape


static func bleacher_shape(item: Item) -> BleacherShape:
	var rng := item._rng()
	var shape := BleacherShape.new()
	shape.tiers = bleacher_tier_count(item.size)
	shape.width = item.size.x
	shape.depth = float(shape.tiers) * BLEACHER_TIER_DEPTH
	shape.base_tint = rng.randf_range(-0.04, 0.06)
	for _t in shape.tiers:
		shape.tier_shades.append(rng.randf_range(-0.028, 0.032))
	var slot_w := 3.3
	var cols := maxi(2, int(floor(shape.width / slot_w)))
	for t in shape.tiers:
		for c in cols:
			# About 62 % occupancy.
			if rng.randf() > 0.62:
				continue
			var u := (float(c) + 0.5) / float(cols)
			var s := Spectator.new()
			var x := (u - 0.5) * shape.width * 0.92 + rng.randf_range(-0.7, 0.7)
			var y_tier := -0.5 * float(shape.tiers) + float(t) + 0.5
			var y := y_tier * BLEACHER_TIER_DEPTH + rng.randf_range(-0.9, 0.9)
			s.pos = Vector2(x, y)
			s.radius = rng.randf_range(0.85, 1.25)
			s.shade = rng.randf_range(0.0, 0.22)
			s.phase = rng.randf() * TAU
			s.bob = rng.randf_range(0.45, 1.0)
			shape.spectators.append(s)
	return shape


static func _parse_size(raw: Variant) -> Vector2:
	if raw is Array and (raw as Array).size() >= 2:
		return Vector2(float(raw[0]), float(raw[1]))
	return BLEACHER_DEFAULT_SIZE
