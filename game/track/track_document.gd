class_name TrackDocument
extends RefCounted

## The single parser of track JSON documents (format `version: 1`, see
## docs/audit/architecture.md §4.1). Indices here are GEOMETRIC space indices;
## TrackModel maps them to play indices.

const VERSION := 1
const DEFAULT_LAPS := 2
const MIN_LAPS := 1
const MAX_LAPS := 6
const DEFAULT_START_HEAT := 6
const DEFAULT_START_STRESS := 3


## A corner as authored: the corner line is the exit frontier of `space`.
class CornerSpec:
	extends RefCounted

	var space: int
	var limit: int
	## Badge on the outside of the loop (true) or the inside.
	var outside: bool
	## Cosmetic badge nudge (world units).
	var badge_offset: Vector2


## Cosmetic kerbs on the geometric inside/outside edges of one space.
class KerbSpec:
	extends RefCounted

	var space: int
	var inside: bool
	var outside: bool


var raw: Dictionary = {}
var name: String = ""
var spline: TrackSpline
var seg_params: TrackSegmenter.Params
## Geometric space whose entry frontier is the start/finish line (not wrapped yet).
var start_space: int = 0
var corners: Array[CornerSpec] = []
var kerbs: Array[KerbSpec] = []
## Flip keys of sectors whose race line is on the outside.
var flipped_sectors: Array[int] = []
var start_heat: int = DEFAULT_START_HEAT
var start_stress: int = DEFAULT_START_STRESS
var default_laps: int = DEFAULT_LAPS
var ground_theme: String = TrackGround.DEFAULT_THEME
var style: TrackStyle
var decorations: Array[TrackDecor.Item] = []


## True for documents in the track format (other JSON files are ignored).
static func is_valid(data: Dictionary) -> bool:
	if data.is_empty() or int(data.get("version", 0)) < VERSION:
		return false
	var spline_data: Variant = data.get("spline", null)
	if not spline_data is Dictionary:
		return false
	var points: Variant = (spline_data as Dictionary).get("points", null)
	return points is Array and not (points as Array).is_empty()


## Parses a document; null if invalid or if the spline has fewer than 3 points.
static func parse(data: Dictionary) -> TrackDocument:
	if not is_valid(data):
		return null
	var doc := TrackDocument.new()
	doc.raw = data.duplicate(true)
	doc.name = str(data.get("name", "")).strip_edges()
	doc.spline = TrackSpline.from_dict(data.get("spline") as Dictionary)
	if doc.spline.point_count() < TrackSpline.MIN_POINTS:
		return null
	doc.seg_params = _parse_segmentation(data.get("segmentation", {}))
	doc.start_space = int(data.get("start_space", 0))
	doc.corners = _parse_corners(data.get("corners", []))
	doc.kerbs = _parse_kerbs(data.get("kerbs", []))
	doc.flipped_sectors = _parse_flips(data.get("sector_flip_race_line", []))
	doc.start_heat = int(data.get("start_heat", DEFAULT_START_HEAT))
	doc.start_stress = int(data.get("start_stress", DEFAULT_START_STRESS))
	doc.default_laps = clampi(int(data.get("default_laps", DEFAULT_LAPS)), MIN_LAPS, MAX_LAPS)
	doc.ground_theme = TrackGround.from_document(data)
	doc.style = TrackStyle.from_document(data)
	doc.decorations = TrackDecor.from_document(data)
	return doc


static func _parse_segmentation(raw_seg: Variant) -> TrackSegmenter.Params:
	var p := TrackSegmenter.Params.new()
	if raw_seg is Dictionary:
		var seg: Dictionary = raw_seg
		p.algorithm = int(seg.get("algorithm", TrackSegmenter.Algorithm.INNER_UNIFORM)) as TrackSegmenter.Algorithm
		p.car_length = float(seg.get("car_length", TrackGeometry.DEFAULT_CAR_LENGTH))
		p.target_space_len = float(seg.get("target_space_len", p.car_length))
		p.forced_space_count = int(seg.get("forced_space_count", 0))
	return p


static func _parse_corners(raw_list: Variant) -> Array[CornerSpec]:
	var out: Array[CornerSpec] = []
	if not raw_list is Array:
		return out
	for item: Variant in raw_list:
		if not item is Dictionary:
			continue
		var entry: Dictionary = item
		var c := CornerSpec.new()
		c.space = int(entry.get("space", -1))
		c.limit = int(entry.get("speed_limit", 0))
		c.outside = bool(entry.get("outside", true))
		var off: Variant = entry.get("offset", null)
		if off is Array and (off as Array).size() >= 2:
			c.badge_offset = Vector2(float(off[0]), float(off[1]))
		out.append(c)
	return out


static func _parse_kerbs(raw_list: Variant) -> Array[KerbSpec]:
	var out: Array[KerbSpec] = []
	if not raw_list is Array:
		return out
	for item: Variant in raw_list:
		if not item is Dictionary:
			continue
		var entry: Dictionary = item
		var k := KerbSpec.new()
		k.space = int(entry.get("space", -1))
		k.inside = bool(entry.get("inside", false))
		k.outside = bool(entry.get("outside", false))
		if k.inside or k.outside:
			out.append(k)
	return out


static func _parse_flips(raw_list: Variant) -> Array[int]:
	var out: Array[int] = []
	if not raw_list is Array:
		return out
	for item: Variant in raw_list:
		if item is Dictionary:
			out.append(int((item as Dictionary).get("key", -1)))
		elif item != null:
			out.append(int(item))
	return out
