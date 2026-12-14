class_name DynamicMusicLibrary
extends Resource
## Every song the [code]Music[/code] autoload can play, as id → resource path.
## A song holds its whole stem set (about 9 MB of Ogg data), so songs load on
## demand: only the songs being heard (or about to be) stay in memory, the
## others are freed with their last reference.

@export var paths: Dictionary[StringName, String] = {}

## Path → id of the one song loading in the background ([method prefetch]).
var _prefetching := ""


## Song ids, in library order.
func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(paths.keys())
	return out


func has_song(song_id: StringName) -> bool:
	return paths.has(song_id)


## The song with `song_id` (loaded now, or picked up from [method prefetch]), or null.
func find_song(song_id: StringName) -> DynamicMusicSong:
	var path: String = paths.get(song_id, "")
	if path.is_empty():
		return null
	if path == _prefetching:
		_prefetching = ""
		var fetched := ResourceLoader.load_threaded_get(path) as DynamicMusicSong
		if fetched != null:
			return fetched
	return ResourceLoader.load(path) as DynamicMusicSong


## Starts loading `song_id` on a background thread (a screen that knows its
## next song: the race after setup). At most one prefetch is kept.
func prefetch(song_id: StringName) -> void:
	var path: String = paths.get(song_id, "")
	if path.is_empty() or path == _prefetching or ResourceLoader.has_cached(path):
		return
	_drop_prefetch()
	if ResourceLoader.load_threaded_request(path) == OK:
		_prefetching = path


func _drop_prefetch() -> void:
	if not _prefetching.is_empty():
		ResourceLoader.load_threaded_get(_prefetching)  # finishes it; the result is dropped
		_prefetching = ""
