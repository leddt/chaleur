class_name TrackValidator
extends RefCounted

## Playability checks of a track. Issues are dictionaries
## `{key: String, severity: "error"|"warning", detail: Dictionary}`;
## French text: Txt.Tracks.issue(issue). Errors make a track unplayable
## (hidden from race pickers, refused by Session.start_*); warnings are advice
## shown in the editor. TrackDocGuard's limits are errors too: a playable
## track is always accepted by online clients.
##
## [codeblock]
## var issues := TrackValidator.check(doc_dict)      # editor: document + name
## var issues := TrackValidator.check_model(model)   # race rules only
## TrackValidator.has_errors(issues)
## [/codeblock]

## Every issue key (Txt.Tracks.issue has a sentence for each).
const KEYS: Array[String] = [
	"invalid_document", "degenerate", "name_empty", "name_too_long", "too_few_spaces", "short_track",
	"start_cards", "no_corner", "corner_limit", "corner_out_of_range", "corner_on_grid",
	"corners_adjacent", "self_intersection", "road_overlap",
	# TrackDocGuard limits: a playable track can always be sent online.
	"too_many_points", "too_much_scenery", "too_many_bleachers", "crowd_too_large", "out_of_bounds",
	"track_too_long", "network_unsafe",
	# Song this build does not have (the race plays the track's default song).
	"music_unknown",
]

const ERROR := "error"
const WARNING := "warning"

const MIN_CORNER_LIMIT := 1
const MAX_CORNER_LIMIT := 8
## Below: unplayable. Below SHORT_SPACES: a warning (shipped tracks: 60-69).
const MIN_SPACES := 12
const SHORT_SPACES := 30
## Grid rows needed for a full field (6 cars, GRID_PER_SPACE per row).
const FULL_FIELD := 6


## Whole check of a raw document (editor): parse, name, then check_model.
static func check(data: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var doc := TrackDocument.parse(data)
	if doc == null:
		out.append(issue("invalid_document", ERROR))
		return out
	var clean := doc.name.strip_edges()
	if clean.is_empty():
		out.append(issue("name_empty", ERROR))
	elif clean.length() > TrackLibrary.MAX_NAME_LENGTH:
		out.append(issue("name_too_long", ERROR, {"max": TrackLibrary.MAX_NAME_LENGTH}))
	var model := TrackModel.from_document(doc, "check")
	if model == null:
		out.append(issue("degenerate", ERROR))
		return out
	out.append_array(check_model(model, doc))
	return out


## Race-relevant checks of a built model ([param doc]: its parsed document,
## for checks of authored data the model drops; parsed from model.document if null).
static func check_model(model: TrackModel, doc: TrackDocument = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if model == null:
		out.append(issue("degenerate", ERROR))
		return out
	var source := doc if doc != null else TrackDocument.parse(model.document)
	var n := model.space_count()
	if n < MIN_SPACES:
		out.append(issue("too_few_spaces", ERROR, {"spaces": n, "min": MIN_SPACES}))
	elif n < SHORT_SPACES:
		out.append(issue("short_track", WARNING, {"spaces": n}))
	if not _in(model.start_heat, 0, TrackDocument.MAX_START_HEAT) \
			or not _in(model.start_stress, 0, TrackDocument.MAX_START_STRESS):
		out.append(issue("start_cards", ERROR, {"max": TrackDocument.MAX_START_HEAT}))
	_check_corners(model, source, out)
	_check_shape(model, out)
	_check_limits(model, source, out)
	if source != null and source.music != "" and not MusicCatalog.has_song(StringName(source.music)):
		out.append(issue("music_unknown", WARNING, {"music": source.music}))
	return out


static func has_errors(issues: Array[Dictionary]) -> bool:
	for i in issues:
		if i.get("severity") == ERROR:
			return true
	return false


static func issue(key: String, severity: String, detail: Dictionary = {}) -> Dictionary:
	return {"key": key, "severity": severity, "detail": detail}


static func _check_corners(model: TrackModel, doc: TrackDocument, out: Array[Dictionary]) -> void:
	var n := model.space_count()
	var corners := model.corners()
	if corners.is_empty():
		out.append(issue("no_corner", ERROR))
	if doc != null:
		for c in doc.corners:
			if c.space < 0 or c.space >= n:
				out.append(issue("corner_out_of_range", WARNING, {"space": c.space, "spaces": n}))
	var grid_rows := ceili(float(FULL_FIELD) / TrackGeometry.GRID_PER_SPACE)
	for i in corners.size():
		var c := corners[i]
		if not _in(c.limit, MIN_CORNER_LIMIT, MAX_CORNER_LIMIT):
			out.append(issue("corner_limit", ERROR,
					{"corner": c.number, "limit": c.limit, "min": MIN_CORNER_LIMIT, "max": MAX_CORNER_LIMIT}))
		# Lines between two grid rows (the last line, k = n-1, is the start line).
		if c.id >= n - grid_rows and c.id < n - 1:
			out.append(issue("corner_on_grid", WARNING, {"corner": c.number}))
		if corners.size() > 1:
			var next := corners[(i + 1) % corners.size()]
			if posmod(next.id - c.id, n) == 1:
				out.append(issue("corners_adjacent", WARNING, {"corner": c.number, "next": next.number}))


## Road crossing itself or overlapping: space centres polyline, O(n²) with n <= 180.
static func _check_shape(model: TrackModel, out: Array[Dictionary]) -> void:
	var n := model.space_count()
	var pts := PackedVector2Array()
	for s in n:
		pts.append(model.space_center(s))
	for i in n:
		for j in range(i + 2, n):
			if i == 0 and j == n - 1:
				continue
			if Geometry2D.segment_intersects_segment(pts[i], pts[(i + 1) % n], pts[j], pts[(j + 1) % n]) != null:
				out.append(issue("self_intersection", WARNING, {"space": i}))
				return
	var width := TrackGeometry.ROAD_HALF_WIDTH * 2.0
	var avg := model.segmentation.total_length / float(n)
	var min_gap := maxi(3, ceili(width * 2.0 / maxf(avg, 1.0)))
	for i in n:
		for j in range(i + min_gap, n):
			if n - (j - i) < min_gap:
				continue
			if pts[i].distance_to(pts[j]) < width * 0.9:
				out.append(issue("road_overlap", WARNING, {"space": i, "other": j}))
				return


## TrackDocGuard limits, with a precise key when possible ("network_unsafe" otherwise).
static func _check_limits(model: TrackModel, doc: TrackDocument, out: Array[Dictionary]) -> void:
	var before := out.size()
	if doc != null:
		if doc.spline.point_count() > TrackDocGuard.MAX_POINTS:
			out.append(issue("too_many_points", ERROR, {"max": TrackDocGuard.MAX_POINTS}))
		if doc.decorations.size() > TrackDocGuard.MAX_DECORATIONS:
			out.append(issue("too_much_scenery", ERROR, {"max": TrackDocGuard.MAX_DECORATIONS}))
		var heavy := TrackDocGuard.scenery_error(doc.decorations)
		if heavy != "":
			out.append(issue(heavy, ERROR, {"max": TrackDocGuard.MAX_BLEACHERS}))
		if not in_bounds(doc):
			out.append(issue("out_of_bounds", ERROR, {"max": int(TrackDocGuard.MAX_COORD)}))
		if doc.spline.control_polygon_length() > TrackDocGuard.MAX_LOOP_LENGTH:
			out.append(issue("track_too_long", ERROR))
	if out.size() == before and TrackDocGuard.check(doc.to_dict() if doc != null else model.document) != "":
		out.append(issue("network_unsafe", ERROR))


## Every point, handle, sign offset and scenery item within ±TrackDocGuard.MAX_COORD.
static func in_bounds(doc: TrackDocument) -> bool:
	for i in doc.spline.point_count():
		var cp := doc.spline.get_point(i)
		if not (_inside(cp.position) and _inside(cp.in_handle) and _inside(cp.out_handle)):
			return false
	for c in doc.corners:
		if not _inside(c.badge_offset):
			return false
	for item in doc.decorations:
		if not _inside(item.position):
			return false
	return true


static func _inside(v: Vector2) -> bool:
	return absf(v.x) <= TrackDocGuard.MAX_COORD and absf(v.y) <= TrackDocGuard.MAX_COORD


static func _in(v: int, lo: int, hi: int) -> bool:
	return v >= lo and v <= hi
