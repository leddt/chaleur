class_name TrackDocGuard
extends RefCounted

## Checks an UNTRUSTED track document (received from the network) before
## TrackDocument.parse touches it: plain JSON-like values only, size cap,
## every field the parser reads has the right type and sane bounds, and the
## loop is short enough that segmentation stays cheap, and the scenery stays
## within the drawing budget (a heavy crowd froze clients for seconds).
## Never trust a doc. TrackValidator applies the same limits to every saved
## track (playable implies network-safe).

## Above what MAX_DECORATIONS items and MAX_POINTS points can weigh: the item
## caps bind first (var_to_bytes size of the document).
const MAX_BYTES := 1024 * 1024
const MAX_DEPTH := 6
const MAX_POINTS := 256
const MAX_CORNERS := 64
const MAX_KERBS := 512
const MAX_FLIPS := 64
const MAX_DECORATIONS := 3000
const MAX_COORD := 20000.0
const MAX_TENSION := 10.0
const MAX_NAME := 64
## Start Heat / Stress cards (the engine builds that many cards).
const MAX_START_CARDS := 20
const MIN_CAR_LENGTH := 8.0
const MAX_CAR_LENGTH := 400.0
## Upper bound of the loop length (control polygon), in world units.
const MAX_LOOP_LENGTH := 120000.0
## Drawing budget: bleachers draw one animated dot per spectator.
const MAX_BLEACHERS := 200
## Sum of width × tiers over every bleacher (shipped tracks: about 3200).
const MAX_CROWD := 100000.0


## "" if [param data] is safe to parse, else "doc_too_large" / "doc_invalid"
## / "doc_too_heavy" (scenery over the drawing budget).
static func check(data: Variant) -> String:
	if not data is Dictionary:
		return "doc_invalid"
	if var_to_bytes(data).size() > MAX_BYTES:
		return "doc_too_large"
	var d: Dictionary = data
	if not (_plain(d, 0) and TrackDocument.is_valid(d) and _fields_ok(d)):
		return "doc_invalid"
	var spline := TrackSpline.from_dict(d["spline"])
	if spline.point_count() < TrackSpline.MIN_POINTS or spline.control_polygon_length() > MAX_LOOP_LENGTH:
		return "doc_invalid"
	if scenery_error(TrackDecor.from_document(d)) != "":
		return "doc_too_heavy"
	return ""


## "" when [param items] fit the drawing budget, else "too_many_bleachers" /
## "crowd_too_large" (TrackValidator issue keys).
static func scenery_error(items: Array[TrackDecor.Item]) -> String:
	var count := 0
	var crowd := 0.0
	for item in items:
		if item.type == TrackDecor.BLEACHERS:
			count += 1
			crowd += item.size.x * float(TrackDecor.bleacher_tier_count(item.size))
	if count > MAX_BLEACHERS:
		return "too_many_bleachers"
	return "crowd_too_large" if crowd > MAX_CROWD else ""


static func _fields_ok(d: Dictionary) -> bool:
	if not (_opt(d, "name", TYPE_STRING) and str(d.get("name", "")).length() <= MAX_NAME):
		return false
	for key in ["version", "start_space", "default_laps"]:
		if d.has(key) and not _int_like(d[key]):
			return false
	for key in ["start_heat", "start_stress"]:
		if d.has(key) and not (_int_like(d[key]) and absf(float(d[key])) <= MAX_START_CARDS):
			return false
	if not _opt(d, "ground_theme", TYPE_STRING):
		return false
	if d.has("music") and not (d["music"] is String and MusicCatalog.is_valid_id(d["music"])):
		return false
	return (_points_ok(d["spline"]["points"]) and _seg_ok(d.get("segmentation", {}))
			and _list_ok(d.get("corners", []), MAX_CORNERS, _corner_ok)
			and _list_ok(d.get("kerbs", []), MAX_KERBS, _kerb_ok)
			and _list_ok(d.get("sector_flip_race_line", []), MAX_FLIPS, _flip_ok)
			and _list_ok(d.get("decorations", []), MAX_DECORATIONS, _decor_ok)
			and _colors_ok(d.get("colors", {})))


static func _points_ok(points: Array) -> bool:
	if points.size() > MAX_POINTS:
		return false
	for p: Variant in points:
		if not p is Dictionary:
			return false
		var e: Dictionary = p
		if not (_coord(e.get("x")) and _coord(e.get("y")) and _opt_int(e, "type")):
			return false
		if e.has("tension") and not (_num(e["tension"]) and absf(float(e["tension"])) <= MAX_TENSION):
			return false
		for h in ["in", "out"]:
			if e.has(h) and not _vec_ok(e[h]):
				return false
	return true


static func _seg_ok(seg: Variant) -> bool:
	if not seg is Dictionary:
		return false
	var s: Dictionary = seg
	for key in ["car_length", "target_space_len"]:
		if s.has(key) and not (_num(s[key]) and float(s[key]) >= MIN_CAR_LENGTH and float(s[key]) <= MAX_CAR_LENGTH):
			return false
	return _opt_int(s, "algorithm") and _opt_int(s, "forced_space_count")


static func _corner_ok(e: Dictionary) -> bool:
	return (_int_like(e.get("space")) and _opt_int(e, "speed_limit") and _opt(e, "outside", TYPE_BOOL)
			and (not e.has("offset") or _vec_ok(e["offset"])))


static func _kerb_ok(e: Dictionary) -> bool:
	return _int_like(e.get("space")) and _opt(e, "inside", TYPE_BOOL) and _opt(e, "outside", TYPE_BOOL)


static func _flip_ok(e: Dictionary) -> bool:
	return _int_like(e.get("key"))


static func _decor_ok(e: Dictionary) -> bool:
	if not (_vec_ok(e.get("position")) and _opt(e, "type", TYPE_STRING) and _opt_int(e, "seed")):
		return false
	for key in ["rotation", "scale"]:
		if e.has(key) and not _num(e[key]):
			return false
	return not e.has("size") or _vec_ok(e["size"])


static func _colors_ok(colors: Variant) -> bool:
	if not colors is Dictionary:
		return false
	for key: Variant in colors:
		var v: Variant = colors[key]
		if v is Dictionary:
			for sub: Variant in v:
				var c: Variant = v[sub]
				if not (c is bool or _color_ok(c)):
					return false
		elif not _color_ok(v):
			return false
	return true


static func _color_ok(v: Variant) -> bool:
	if not v is Array or (v as Array).size() < 3 or (v as Array).size() > 4:
		return false
	for x: Variant in v:
		if not (_num(x) and absf(float(x)) <= 16.0):
			return false
	return true


## Optional list of dictionaries, each accepted by [param item_ok].
static func _list_ok(v: Variant, max_size: int, item_ok: Callable) -> bool:
	if not v is Array or (v as Array).size() > max_size:
		return false
	for item: Variant in v:
		if not (item is Dictionary and bool(item_ok.call(item))):
			return false
	return true


## Only Dictionary (String keys) / Array / String / int / finite float / bool / null.
static func _plain(v: Variant, depth: int) -> bool:
	if depth > MAX_DEPTH:
		return false
	match typeof(v):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING:
			return true
		TYPE_FLOAT:
			return is_finite(v)
		TYPE_ARRAY:
			for item: Variant in v:
				if not _plain(item, depth + 1):
					return false
			return true
		TYPE_DICTIONARY:
			for key: Variant in v:
				if not key is String or not _plain(v[key], depth + 1):
					return false
			return true
	return false


static func _num(v: Variant) -> bool:
	return v is int or (v is float and is_finite(v))


## JSON numbers arrive as floats: accept whole floats as ints.
static func _int_like(v: Variant) -> bool:
	return v is int or (v is float and is_finite(v) and absf(v) < 1e12 and float(v) == roundf(v))


static func _coord(v: Variant) -> bool:
	return _num(v) and absf(float(v)) <= MAX_COORD


static func _vec_ok(v: Variant) -> bool:
	return v is Array and (v as Array).size() == 2 and _coord(v[0]) and _coord(v[1])


static func _opt(d: Dictionary, key: String, type: int) -> bool:
	return not d.has(key) or typeof(d[key]) == type


static func _opt_int(d: Dictionary, key: String) -> bool:
	return not d.has(key) or _int_like(d[key])
