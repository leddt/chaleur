extends RefCounted
## Track file writes behind TrackLibrary's write API (use TrackLibrary.*).
## Every failure sets TrackLibrary.last_error; every write invalidates the
## cached model so the next TrackLibrary.load re-reads the file.

const MAX_SLUG_LENGTH := 40
## Temporary file of an atomic write (TrackLibrary lists only *.json).
const TMP_SUFFIX := ".tmp"
const _ACCENTS := {
	"à": "a", "â": "a", "ä": "a", "á": "a", "ã": "a", "å": "a", "ç": "c", "é": "e", "è": "e",
	"ê": "e", "ë": "e", "î": "i", "ï": "i", "í": "i", "ì": "i", "ô": "o", "ö": "o", "ó": "o",
	"ò": "o", "õ": "o", "ù": "u", "û": "u", "ü": "u", "ú": "u", "ÿ": "y", "ñ": "n",
	"œ": "oe", "æ": "ae",
}


static func save_user(doc: Dictionary, track_name: String, existing_id: String) -> String:
	var clean := track_name.strip_edges()
	var keep_id := TrackLibrary.is_user_id(existing_id) and TrackLibrary.is_valid_id(existing_id) \
			and FileAccess.file_exists(TrackLibrary.path_for(existing_id))
	if not _check_name(clean, existing_id if keep_id else ""):
		return ""
	var track_id := existing_id if keep_id else _free_user_id(slugify(clean))
	if not keep_id and existing_id != "":
		doc = _pin_song(doc, existing_id)  # a new id would hash to another default song
	return _write(track_id, doc, clean)


static func save_builtin(doc: Dictionary, basename: String) -> String:
	if not TrackLibrary.can_write_builtin():
		return _fail("builtin_readonly")
	var track_id := slugify(basename)
	if not _check_name(str(doc.get("name", "")).strip_edges(), track_id):
		return ""
	return _write(track_id, doc, str(doc["name"]).strip_edges())


static func duplicate_track(track_id: String, new_name: String) -> String:
	var data := TrackLibrary.read_document(track_id)
	if data.is_empty():
		return _fail("not_found")
	return save_user(_pin_song(data, track_id), new_name, "")


## A copy of [param doc] that names the song [param source_id] plays (a track
## without a "music" key gets a default hashed from its id: a copy under a new
## id keeps its source's song).
static func _pin_song(doc: Dictionary, source_id: String) -> Dictionary:
	if doc.has("music"):
		return doc
	var out := doc.duplicate()
	out["music"] = String(MusicCatalog.for_track(source_id, doc))
	return out


static func rename(track_id: String, new_name: String) -> bool:
	if not TrackLibrary.is_user_id(track_id):
		return _refuse("builtin_readonly")
	var data := TrackLibrary.read_document(track_id)
	if data.is_empty():
		return _refuse("not_found")
	return save_user(data, new_name, track_id) != ""


static func delete_user(track_id: String) -> bool:
	TrackLibrary.last_error = ""
	if not TrackLibrary.is_user_id(track_id) or not TrackLibrary.is_valid_id(track_id):
		return _refuse("builtin_readonly")
	var path := TrackLibrary.path_for(track_id)
	if not FileAccess.file_exists(path):
		return _refuse("not_found")
	TrackLibrary.invalidate(track_id)
	if DirAccess.remove_absolute(path) != OK:
		return _refuse("write_failed")
	return true


static func name_error(track_name: String, except_id: String) -> String:
	var clean := track_name.strip_edges()
	if clean.is_empty():
		return "name_empty"
	if clean.length() > TrackLibrary.MAX_NAME_LENGTH:
		return "name_too_long"
	for track_info in TrackLibrary.list():
		if track_info.id != except_id and track_info.name.strip_edges().to_lower() == clean.to_lower():
			return "name_taken"
	return ""


static func unique_name(base: String, suffix: String) -> String:
	var root := base.strip_edges()
	if root.is_empty():
		root = suffix
	var n := 1
	while n < 1000:
		var tail := " (%s)" % suffix if n == 1 else " (%s %d)" % [suffix, n]
		var candidate := root.left(TrackLibrary.MAX_NAME_LENGTH - tail.length()).strip_edges() + tail
		if name_error(candidate, "") == "":
			return candidate
		n += 1
	return root


## Accents replaced by their base letter (lower-case input): "épingle" -> "epingle".
static func fold_accents(text: String) -> String:
	var out := ""
	for ch in text:
		out += str(_ACCENTS.get(ch, ch))
	return out


static func slugify(track_name: String) -> String:
	var out := ""
	for ch in track_name.strip_edges().to_lower():
		var c: String = _ACCENTS.get(ch, ch)
		if c.length() > 1 or (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			out += c
		elif ch in " -_'." and not out.ends_with("_"):
			out += "_"
	out = out.substr(0, MAX_SLUG_LENGTH).trim_prefix("_").trim_suffix("_")
	return out if not out.is_empty() else "piste"


# --- Internals -------------------------------------------------------------------------

static func _check_name(clean: String, except_id: String) -> bool:
	var err := name_error(clean, except_id)
	if err != "":
		_fail(err)
	return err == ""


## "user:<slug>", or "user:<slug>_2", "_3"… when taken (by a file of any kind).
static func _free_user_id(slug: String) -> String:
	var candidate := TrackLibrary.USER_PREFIX + slug
	var n := 2
	while FileAccess.file_exists(TrackLibrary.path_for(candidate)):
		candidate = "%s%s_%d" % [TrackLibrary.USER_PREFIX, slug, n]
		n += 1
	return candidate


static func _write(track_id: String, doc: Dictionary, track_name: String) -> String:
	var parsed := TrackDocument.parse(doc)
	if parsed == null:
		return _fail("invalid_document")
	parsed.name = track_name
	var path := TrackLibrary.path_for(track_id)
	if not DirAccess.dir_exists_absolute(path.get_base_dir()):
		if DirAccess.make_dir_recursive_absolute(path.get_base_dir()) != OK:
			return _fail("write_failed")
	if not write_atomic(path, JSON.stringify(parsed.to_dict(), "\t")):
		return _fail("write_failed")
	TrackLibrary.invalidate(track_id)
	TrackLibrary.last_error = ""
	return track_id


## Writes [param text] to `<path>.tmp`, checks it, then renames it over
## [param path]: a crash or a full disk never leaves a truncated track (the
## previous version stays). False (tmp removed) on any error.
static func write_atomic(path: String, text: String) -> bool:
	var tmp := path + TMP_SUFFIX
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	var ok := file.store_string(text) and file.get_error() == OK
	file.close()
	if ok:
		ok = FileAccess.get_file_as_string(tmp) == text
	if ok and DirAccess.rename_absolute(tmp, path) != OK:
		ok = false
	if not ok and FileAccess.file_exists(tmp):
		DirAccess.remove_absolute(tmp)
	return ok


static func _fail(key: String) -> String:
	TrackLibrary.last_error = key
	return ""


static func _refuse(key: String) -> bool:
	_fail(key)
	return false
