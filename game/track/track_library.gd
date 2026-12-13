class_name TrackLibrary
extends RefCounted

## Lists, loads and saves tracks. Built-in tracks: `res://assets/tracks/*.json`
## (id = file basename, shipped, read-only for players). Player tracks:
## `user://tracks/*.json` (id = "user:" + basename). Loaded models are cached
## per id and reloaded when the file's modification time changes; their
## summaries (TrackInfo) are also kept across launches (track_index.gd, keyed
## by file content) so listing many tracks stays fast.
## Writes (save_user, duplicate_track, rename, delete_user, save_builtin) live in
## track_store.gd; failures leave a key in `last_error` (Txt.Tracks.error).

const BUILTIN_DIR := "res://assets/tracks"
const USER_DIR := "user://tracks"
const USER_PREFIX := "user:"
const MAX_NAME_LENGTH := 40
const _Store := preload("res://track/track_store.gd")
const _Index := preload("res://track/track_index.gd")

## Directories actually used (tests point them at scratch folders).
static var builtin_dir := BUILTIN_DIR
static var user_dir := USER_DIR
## Error key of the last failed write ("" after a success).
static var last_error := ""
## Tests: force can_write_builtin() (null = automatic).
static var builtin_writable_override: Variant = null

static var _cache: Dictionary = {} ## id -> {mtime, md5, model (null until needed), info}


## Every valid track: built-ins first, then player tracks, each sorted by name.
## [param playable_only]: skip tracks with TrackValidator errors (race pickers).
static func list(playable_only: bool = false) -> Array[TrackInfo]:
	var out := list_builtin(playable_only)
	out.append_array(list_user(playable_only))
	return out


static func list_builtin(playable_only: bool = false) -> Array[TrackInfo]:
	return _list_dir(builtin_dir, "", playable_only)


static func list_user(playable_only: bool = false) -> Array[TrackInfo]:
	return _list_dir(user_dir, USER_PREFIX, playable_only)


## Summary of one track; null if missing or invalid. Does not build the
## model when the persistent index already knows this file's content.
static func info(track_id: String) -> TrackInfo:
	var entry := _entry(track_id, false)
	return entry.get("info") as TrackInfo if not entry.is_empty() else null


## Loads a track by id (cached); null if missing, invalid or a bad id.
static func load(track_id: String) -> TrackModel:
	var entry := _entry(track_id, true)
	return entry.get("model") as TrackModel if not entry.is_empty() else null


## Builds a model from a raw document (trusted: local file, save); not cached.
static func from_document(data: Dictionary, track_id: String) -> TrackModel:
	return TrackModel.from_document(TrackDocument.parse(data), track_id)


## Builds a model from an UNTRUSTED document (received from the network):
## TrackDocGuard checks size, types and bounds first. Null if refused.
static func from_remote(data: Variant, track_id: String) -> TrackModel:
	if TrackDocGuard.check(data) != "":
		return null
	return from_document(data as Dictionary, track_id)


## The raw JSON of a track file ({} if missing / invalid): for the editor.
static func read_document(track_id: String) -> Dictionary:
	return read_json(path_for(track_id)) if is_valid_id(track_id) else {}


## Forgets the cached model of [param track_id] (next load re-reads the file).
static func invalidate(track_id: String) -> void:
	_cache.erase(track_id)


static func clear_cache() -> void:
	_cache.clear()
	_Index.reset()


static func is_user_id(track_id: String) -> bool:
	return track_id.begins_with(USER_PREFIX)


static func is_builtin_id(track_id: String) -> bool:
	return is_valid_id(track_id) and not is_user_id(track_id)


## Ids are a basename of [a-z0-9_-] (optionally "user:"-prefixed): never a path.
static func is_valid_id(track_id: String) -> bool:
	var base := track_id.trim_prefix(USER_PREFIX)
	if base.is_empty() or base.length() > 64:
		return false
	for ch in base:
		if not ch in "abcdefghijklmnopqrstuvwxyz0123456789_-":
			return false
	return true


## File path of a track id.
static func path_for(track_id: String) -> String:
	if is_user_id(track_id):
		return "%s/%s.json" % [user_dir, track_id.trim_prefix(USER_PREFIX)]
	return "%s/%s.json" % [builtin_dir, track_id]


## Parsed JSON object at `path`, or {} if missing/invalid.
static func read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


# --- Writes (track_store.gd) -----------------------------------------------------------

## True only when running from the project sources (editor binary, feature
## "editor": tools/godot.sh). Exported games, debug or release, never write
## built-in tracks (res:// is a read-only pack there).
static func can_write_builtin() -> bool:
	if builtin_writable_override != null:
		return bool(builtin_writable_override)
	return OS.has_feature("editor")


## Saves a player track; returns its id ("" + last_error on failure).
## [param existing_id] "user:x": overwrite that file (the id stays even if
## the name changed); "" or a built-in id: a new file named after the slug of
## [param track_name] (never overwrites another track).
static func save_user(doc: Dictionary, track_name: String, existing_id: String = "") -> String:
	return _Store.save_user(doc, track_name, existing_id)


## Developer only (can_write_builtin()): writes <builtin_dir>/<basename>.json.
static func save_builtin(doc: Dictionary, basename: String) -> String:
	return _Store.save_builtin(doc, basename)


## Copies any track to a new player track named [param new_name].
static func duplicate_track(track_id: String, new_name: String) -> String:
	return _Store.duplicate_track(track_id, new_name)


## Renames a player track (same id). False + last_error.
static func rename(track_id: String, new_name: String) -> bool:
	return _Store.rename(track_id, new_name)


## Deletes a player track; built-ins are refused ("builtin_readonly").
static func delete_user(track_id: String) -> bool:
	return _Store.delete_user(track_id)


## "" if [param track_name] can name a track (other than [param except_id]),
## else "name_empty" / "name_too_long" / "name_taken".
static func name_error(track_name: String, except_id: String = "") -> String:
	return _Store.name_error(track_name, except_id)


## A free name from [param base]: "Limoilou (copie)", "Limoilou (copie 2)"…
static func unique_name(base: String, suffix: String = "copie") -> String:
	return _Store.unique_name(base, suffix)


## File-safe basename of a name ("Côte-Nord !" -> "cote_nord").
static func slugify(track_name: String) -> String:
	return _Store.slugify(track_name)


# --- Internals -------------------------------------------------------------------------

static func _list_dir(dir_path: String, prefix: String, playable_only: bool) -> Array[TrackInfo]:
	var out: Array[TrackInfo] = []
	if not DirAccess.dir_exists_absolute(dir_path):
		return out
	for file_name in DirAccess.get_files_at(dir_path):
		if file_name.get_extension() != "json":
			continue
		var track_info := info(prefix + file_name.get_basename())
		if track_info != null and (track_info.playable or not playable_only):
			out.append(track_info)
	_Index.flush()
	out.sort_custom(func(a: TrackInfo, b: TrackInfo) -> bool:
		var c := sort_key(a.name).naturalnocasecmp_to(sort_key(b.name))
		return c < 0 if c != 0 else a.id < b.id)
	return out


## Name as sorted: lower case, accents folded ("Épingle" sorts with "E", not after "Z").
static func sort_key(track_name: String) -> String:
	return _Store.fold_accents(track_name.strip_edges().to_lower())


## Cache entry of [param track_id] ({} if missing / invalid), with its model
## built when [param need_model].
static func _entry(track_id: String, need_model: bool) -> Dictionary:
	if not is_valid_id(track_id):
		return {}
	var path := path_for(track_id)
	if not FileAccess.file_exists(path):
		_cache.erase(track_id)
		return {}
	var mtime := FileAccess.get_modified_time(path)
	var entry: Dictionary = _cache.get(track_id, {})
	if entry.is_empty() or int(entry["mtime"]) != mtime:
		entry = {"mtime": mtime, "model": null, "info": null, "md5": FileAccess.get_md5(path)}
		var known := _Index.lookup(str(entry["md5"]))
		if not known.is_empty():
			entry["info"] = _Index.to_info(known, track_id, path, mtime)
		_cache[track_id] = entry
	if entry["info"] != null and not need_model:
		return entry
	if entry["model"] == null:
		var model := from_document(read_json(path), track_id)
		if model == null:
			_cache.erase(track_id)
			return {}
		entry["model"] = model
	if entry["info"] == null:
		var summary := _Index.summary_of(entry["model"])
		_Index.store(str(entry["md5"]), summary)
		entry["info"] = _Index.to_info(summary, track_id, path, mtime)
	return entry
