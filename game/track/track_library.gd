class_name TrackLibrary
extends RefCounted

## Lists and loads tracks: built-in `res://assets/tracks/*.json` (id = file
## basename) and player tracks `user://tracks/*.json` (id = "user:" + basename).
## Loaded models are cached (segmentation is not free).

const BUILTIN_DIR := "res://assets/tracks"
const USER_DIR := "user://tracks"
const USER_PREFIX := "user:"

static var _cache: Dictionary = {} ## id -> TrackModel


## Every valid track, sorted by name.
static func list() -> Array[TrackInfo]:
	var out: Array[TrackInfo] = []
	for track_id in _ids_in(BUILTIN_DIR, "") + _ids_in(USER_DIR, USER_PREFIX):
		var model := TrackLibrary.load(track_id)
		if model == null:
			continue
		var info := TrackInfo.new()
		info.id = model.id
		info.name = model.name
		info.default_laps = model.default_laps
		info.space_count = model.space_count()
		info.corner_count = model.corners().size()
		out.append(info)
	out.sort_custom(func(a: TrackInfo, b: TrackInfo) -> bool: return a.name.naturalnocasecmp_to(b.name) < 0)
	return out


## Loads a track by id (cached); null if missing or invalid.
static func load(track_id: String) -> TrackModel:
	if _cache.has(track_id):
		return _cache[track_id]
	var model := from_document(read_json(path_for(track_id)), track_id)
	if model != null:
		_cache[track_id] = model
	return model


## Builds a model from a raw document (e.g. received from the host); not cached.
static func from_document(data: Dictionary, track_id: String) -> TrackModel:
	return TrackModel.from_document(TrackDocument.parse(data), track_id)


## File path of a track id.
static func path_for(track_id: String) -> String:
	if track_id.begins_with(USER_PREFIX):
		return "%s/%s.json" % [USER_DIR, track_id.trim_prefix(USER_PREFIX)]
	return "%s/%s.json" % [BUILTIN_DIR, track_id]


## Parsed JSON object at `path`, or {} if missing/invalid.
static func read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


static func _ids_in(dir_path: String, prefix: String) -> Array[String]:
	var ids: Array[String] = []
	if not DirAccess.dir_exists_absolute(dir_path):
		return ids
	for file_name in DirAccess.get_files_at(dir_path):
		if file_name.get_extension() == "json":
			ids.append(prefix + file_name.get_basename())
	return ids
