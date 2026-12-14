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
## Editor bounds (v1): start Heat / Stress cards.
const MAX_START_HEAT := 12
const MAX_START_STRESS := 12

## Keys written by to_dict (other keys of `raw` are copied through).
const _WRITTEN_KEYS: Array[String] = [
	"version", "name", "ground_theme", "colors", "spline", "segmentation", "start_space",
	"start_heat", "start_stress", "default_laps", "corners", "kerbs", "sector_flip_race_line",
	"decorations", "music",
]
## Pre-`colors` flat asphalt keys (read by TrackStyle, replaced by `colors`).
const _LEGACY_KEYS: Array[String] = [
	"asphalt_color", "asphalt_grain_dark", "asphalt_grain_light", "asphalt_grain_locked",
]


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
var spline: TrackSpline = TrackSpline.new()
var seg_params: TrackSegmenter.Params = TrackSegmenter.Params.new()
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
var style: TrackStyle = TrackStyle.new()
var decorations: Array[TrackDecor.Item] = []
## Song id the track's races play (MusicCatalog); "" = none chosen (older
## documents: the catalog picks a stable default). A malformed id is dropped
## on parse. Written only when set.
var music: String = ""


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
	var song: Variant = data.get("music", "")
	doc.music = song if song is String and MusicCatalog.is_valid_id(song) else ""
	return doc


## A fresh document for the editor: the v1 default oval, default settings.
static func create_default(track_name: String = "") -> TrackDocument:
	var doc := TrackDocument.new()
	doc.name = track_name.strip_edges()
	doc.spline = TrackSpline.make_default_oval()
	doc.seg_params = TrackSegmenter.Params.new()
	doc.seg_params.target_space_len = doc.seg_params.car_length
	doc.style = TrackStyle.new()
	return doc


## The JSON document (v1 layout, inverse of parse): every known field is
## written from the parsed values; unknown keys of `raw` are kept.
func to_dict() -> Dictionary:
	var out := {}
	for key: Variant in raw:
		if not str(key) in _WRITTEN_KEYS and not str(key) in _LEGACY_KEYS:
			out[key] = raw[key]
	var corner_list: Array = []
	for c in _sorted_by_space(corners):
		var spec: CornerSpec = c
		corner_list.append({"space": spec.space, "speed_limit": spec.limit, "outside": spec.outside,
				"offset": [spec.badge_offset.x, spec.badge_offset.y]})
	var kerb_list: Array = []
	for k in _sorted_by_space(kerbs):
		var kerb: KerbSpec = k
		if kerb.inside or kerb.outside:
			kerb_list.append({"space": kerb.space, "inside": kerb.inside, "outside": kerb.outside})
	var keys := flipped_sectors.duplicate()
	keys.sort()
	var flips: Array = []
	for key in keys:
		flips.append({"key": key})
	out.merge({
		"version": VERSION, "name": name, "ground_theme": TrackGround.normalize(ground_theme),
		"colors": (style if style != null else TrackStyle.new()).to_colors_document(),
		"spline": spline.to_dict(),
		"segmentation": {"algorithm": int(seg_params.algorithm), "car_length": seg_params.car_length,
				"target_space_len": seg_params.target_space_len,
				"forced_space_count": seg_params.forced_space_count},
		"start_space": start_space, "start_heat": start_heat, "start_stress": start_stress,
		"default_laps": default_laps, "corners": corner_list, "kerbs": kerb_list,
		"sector_flip_race_line": flips, "decorations": TrackDecor.to_document(decorations),
	}, true)
	if music != "":
		out["music"] = music
	return out


static func _sorted_by_space(items: Array) -> Array:
	var out := items.duplicate()
	out.sort_custom(func(a: Variant, b: Variant) -> bool: return int(a.space) < int(b.space))
	return out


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
