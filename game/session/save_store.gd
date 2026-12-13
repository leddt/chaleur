extends RefCounted
## The local race save (`user://saves/current.json`): one JSON file written
## atomically (temp file + rename). See session/README.md for the format.

const DEFAULT_PATH := "user://saves/current.json"
const FORMAT := "chaleur-save"
const VERSION := 1

var path := DEFAULT_PATH


func _init(p_path: String = DEFAULT_PATH) -> void:
	path = p_path


func exists() -> bool:
	return FileAccess.file_exists(path)


## Writes [param data] (adds `format` / `version`). Returns OK or an error.
func write(data: Dictionary) -> Error:
	var dir := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		var made := DirAccess.make_dir_recursive_absolute(dir)
		if made != OK:
			return made
	var payload := data.duplicate()
	payload["format"] = FORMAT
	payload["version"] = VERSION
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(payload))
	f.close()
	return DirAccess.rename_absolute(tmp, path)


## The saved dictionary, or {} if missing, unreadable or of another format.
func read() -> Dictionary:
	if not exists():
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return {}
	var d: Dictionary = parsed
	if str(d.get("format", "")) != FORMAT or int(d.get("version", 0)) != VERSION:
		return {}
	return d


func delete() -> void:
	if exists():
		DirAccess.remove_absolute(path)
