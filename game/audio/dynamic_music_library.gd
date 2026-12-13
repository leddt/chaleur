class_name DynamicMusicLibrary
extends Resource
## All songs the [code]Music[/code] autoload can play.

@export var songs: Array[DynamicMusicSong] = []


## The song with `song_id`, or null.
func find_song(song_id: StringName) -> DynamicMusicSong:
	for song in songs:
		if song != null and song.id == song_id:
			return song
	return null
