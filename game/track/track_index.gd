extends RefCounted
## Persistent cache of track summaries (name, counts, validator issues) keyed
## by the MD5 of the track file, so listing the library does not rebuild and
## validate every track at each launch (about 8 ms per track). Stored in a
## ConfigFile (value types survive: issue details stay ints). Internal to
## TrackLibrary.

## Bump when TrackModel / TrackValidator change what a summary holds.
const VERSION := 3
## Oldest entries are dropped past this count.
const MAX_ENTRIES := 400
const SECTION := "tracks"

## Index file (tests point it at a scratch file).
static var path := "user://track_index.cfg"

static var _entries: Dictionary = {} ## md5 -> summary Dictionary
static var _revision := 0
static var _loaded_from := ""
static var _dirty := false


## The summary stored for a file of this [param md5] ({} if unknown).
static func lookup(md5: String) -> Dictionary:
	_ensure_loaded()
	var entry: Variant = _entries.get(md5)
	if entry is Dictionary and int((entry as Dictionary).get("v", 0)) == VERSION:
		return entry
	return {}


static func store(md5: String, summary: Dictionary) -> void:
	_ensure_loaded()
	var entry := summary.duplicate(true)
	entry["v"] = VERSION
	_entries.erase(md5)
	_entries[md5] = entry
	while _entries.size() > MAX_ENTRIES:
		_entries.erase(_entries.keys()[0])
	_dirty = true


## What the index keeps of a model (no id: the same content may live at two ids).
static func summary_of(model: TrackModel) -> Dictionary:
	return {
		"name": model.name if model.name != model.id else "", "laps": model.default_laps,
		"spaces": model.space_count(), "corners": model.corners().size(),
		"issues": TrackValidator.check_model(model), "music": str(model.document.get("music", "")),
	}


## A TrackInfo for [param track_id] from a stored summary (new revision).
static func to_info(summary: Dictionary, track_id: String, file_path: String, mtime: int) -> TrackInfo:
	var out := TrackInfo.new()
	out.id = track_id
	var doc_name := str(summary.get("name", ""))
	out.name = doc_name if doc_name != "" else track_id
	out.is_builtin = not TrackLibrary.is_user_id(track_id)
	out.path = file_path
	out.modified = mtime
	_revision += 1
	out.revision = _revision
	out.default_laps = int(summary.get("laps", 1))
	out.space_count = int(summary.get("spaces", 0))
	out.corner_count = int(summary.get("corners", 0))
	out.issues.assign(summary.get("issues", []))
	out.music = MusicCatalog.for_track(track_id, {"music": str(summary.get("music", ""))})
	out.playable = not TrackValidator.has_errors(out.issues)
	return out


## Writes the index if it changed since the last flush.
static func flush() -> void:
	if not _dirty:
		return
	_dirty = false
	var cfg := ConfigFile.new()
	for md5: String in _entries:
		cfg.set_value(SECTION, md5, _entries[md5])
	if cfg.save(path) != OK:
		push_warning("TrackIndex: cannot write %s" % path)


## Forgets the in-memory copy (the file is re-read on the next lookup).
static func reset() -> void:
	_entries.clear()
	_loaded_from = ""
	_dirty = false


static func _ensure_loaded() -> void:
	if _loaded_from == path:
		return
	_entries.clear()
	_dirty = false
	_loaded_from = path
	if not FileAccess.file_exists(path):
		return
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK or not cfg.has_section(SECTION):
		return
	for md5 in cfg.get_section_keys(SECTION):
		var entry: Variant = cfg.get_value(SECTION, md5)
		if entry is Dictionary:
			_entries[md5] = entry
