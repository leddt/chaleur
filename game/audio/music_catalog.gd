class_name MusicCatalog
extends RefCounted
## Which songs exist and which one plays where (audio/README.md "Songs").
## Pure data: no Node, no resource loading (the track validator and the
## network guard use it). French titles and theme sentences live in
## `Txt.Music` (ui/text); the tests check that every id below is in
## `music/library.tres` and the other way round.
##
## [codeblock]
## var song := MusicCatalog.for_track(Session.track_id, Session.track_model().document)
## Music.request(song, &"race_calm")
## [/codeblock]

## Menus, setup, lobby, « Circuits »: the game's main theme.
const MAIN_THEME := &"ligne_droite"
## Default of a track created in the editor.
const NEW_TRACK_SONG := &"paddock_74"
## Every song, in the order the editor lists them.
const SONGS: Array[StringName] = [&"ligne_droite", &"paddock_74", &"reel_du_pilote", &"grille_de_depart", &"coop"]
## Songs a track without a (known) "music" key may get, picked by a stable hash
## of its id. The main theme stays for the menus, coop is the older soundtrack.
const DEFAULT_POOL: Array[StringName] = [&"paddock_74", &"reel_du_pilote", &"grille_de_depart"]
## Document key limits (TrackDocGuard): `[a-z0-9_]`, at most this many characters.
const MAX_ID_LENGTH := 40


static func has_song(id: StringName) -> bool:
	return SONGS.has(id)


## True for a string the track document may carry under "music" (format only,
## the song may be unknown to this build).
static func is_valid_id(id: String) -> bool:
	if id.is_empty() or id.length() > MAX_ID_LENGTH:
		return false
	for c in id:
		if not (c >= "a" and c <= "z") and not (c >= "0" and c <= "9") and c != "_":
			return false
	return true


## The song a track plays: its document's "music" when this build knows it,
## else [method default_for_track].
static func for_track(track_id: String, document: Dictionary) -> StringName:
	var wanted: Variant = document.get("music", null)
	if wanted is String and has_song(StringName(wanted)):
		return StringName(wanted)
	return default_for_track(track_id)


## Stable default for a track without a known song (FNV-1a over the id, the
## same on every install and platform: online clients hear the host's song).
static func default_for_track(track_id: String) -> StringName:
	var h := 2166136261
	for b in track_id.to_utf8_buffer():
		h = ((h ^ b) * 16777619) & 0xFFFFFFFF
	return DEFAULT_POOL[h % DEFAULT_POOL.size()]
