extends GutTest
## Every song of the library: valid, whole-bar loops, every context, stingers,
## catalogue in sync, loaded on demand, and the measured loudness
## (game/audio/music/loudness.json, from tools/music/song_tres.py loudness):
## each context at the same level on every song, race_tense 6+ dB over race_calm.

const MusicScript := preload("res://audio/music.gd")
const LOUDNESS := "res://audio/music/loudness.json"
## Context loudness targets of tools/music/song_tres.py (CONTEXT_TARGETS).
const TARGETS := {
	"menu": -16.0, "lobby": -18.5, "garage": -17.0, "race_calm": -21.0, "final_lap_calm": -19.0,
	"race_tense": -14.8, "final_lap": -14.0, "podium": -15.5,
}

var _loudness: Dictionary


func before_all() -> void:
	_loudness = JSON.parse_string(FileAccess.get_file_as_string(LOUDNESS))


func _songs() -> Array[DynamicMusicSong]:
	var out: Array[DynamicMusicSong] = []
	for id in MusicScript.LIBRARY.ids():
		out.append(MusicScript.LIBRARY.find_song(id))
	return out


func test_library_holds_paths_and_loads_songs_on_demand() -> void:
	var library: DynamicMusicLibrary = MusicScript.LIBRARY
	assert_eq(library.ids().size(), MusicCatalog.SONGS.size())
	for id in library.ids():
		assert_true(library.paths[id].begins_with("res://audio/music/"), "%s is a path, not a loaded song" % id)
		var song := library.find_song(id)
		assert_not_null(song, "%s loads" % id)
		assert_eq(song.id, id, "%s: the resource's id matches its key" % id)
	assert_null(library.find_song(&"nope"))


func test_catalog_and_library_list_the_same_songs() -> void:
	var ids: Array[StringName] = []
	for song in _songs():
		ids.append(song.id)
	assert_eq(ids.size(), MusicCatalog.SONGS.size())
	for id in MusicCatalog.SONGS:
		assert_has(ids, id)
		assert_ne(Txt.Music.title(id), Txt.Music.UNKNOWN_TITLE, "%s has a French title" % id)
		assert_ne(Txt.Music.theme(id), "", "%s has a theme sentence" % id)
	assert_has(ids, MusicCatalog.MAIN_THEME)
	assert_has(ids, MusicCatalog.NEW_TRACK_SONG)
	for id in MusicCatalog.DEFAULT_POOL:
		assert_has(ids, id)


func test_every_song_validates_and_loops_whole_bars() -> void:
	for song in _songs():
		assert_eq(song.validation_errors(), PackedStringArray(), "%s is valid" % song.id)
		var bars := -1.0
		for stem in song.stems:
			var b := stem.stream.get_length() / song.bar_seconds()
			assert_almost_eq(b, roundf(b), 0.002, "%s/%s whole bars" % [song.id, stem.id])
			if bars < 0.0:
				bars = b
			assert_almost_eq(b, bars, 0.002, "%s/%s same length as the other stems" % [song.id, stem.id])


func test_every_song_has_every_context_and_both_stingers() -> void:
	for song in _songs():
		for context in MusicScript.CONTEXTS:
			assert_not_null(song.find_mix(context), "%s: mix for %s" % [song.id, context])
		assert_has(MusicScript.CONTEXTS, song.default_context)
		for id: StringName in [&"final_lap", &"victory"]:
			assert_not_null(song.stingers.get(id), "%s: stinger %s" % [song.id, id])


func test_loudness_report_matches_the_resources() -> void:
	for song in _songs():
		var entry: Dictionary = _loudness.get(String(song.id), {})
		assert_false(entry.is_empty(), "%s measured (run tools/music/song_tres.py loudness)" % song.id)
		if entry.is_empty():
			continue
		for stem in song.stems:
			assert_almost_eq(float(entry["trims"][String(stem.id)]), stem.trim_db, 0.05, "%s/%s trim" % [song.id, stem.id])
		for mix in song.mixes:
			var levels: Dictionary = entry["contexts"][String(mix.context)]["levels"]
			for stem in song.stems:
				assert_almost_eq(float(levels[String(stem.id)]), mix.level_for(stem.id), 0.005,
						"%s/%s/%s level" % [song.id, mix.context, stem.id])


func _lufs(song: StringName, context: String) -> float:
	return float(_loudness[String(song)]["contexts"][context]["lufs"])


func test_tense_is_louder_than_calm_and_final_lap_calm_sits_between() -> void:
	for song in _songs():
		if not _loudness.has(String(song.id)):
			continue
		var calm := _lufs(song.id, "race_calm")
		var tense := _lufs(song.id, "race_tense")
		assert_gt(tense - calm, 6.0, "%s: race_tense %.1f vs race_calm %.1f LUFS" % [song.id, tense, calm])
		assert_gt(_lufs(song.id, "final_lap"), tense - 0.5, "%s: final lap at least as hot" % song.id)
		var soft := _lufs(song.id, "final_lap_calm")
		assert_between(soft, calm, _lufs(song.id, "final_lap"), "%s: final_lap_calm between" % song.id)
		assert_gt(_lufs(song.id, "final_lap") - soft, 4.5, "%s: final lap deciding vs resolving" % song.id)
		assert_lt(_lufs(song.id, "final_lap"), -12.0, "%s: loudest context leaves headroom" % song.id)


func test_every_context_plays_at_the_same_loudness_on_every_song() -> void:
	for context: String in TARGETS:
		var lo := INF
		var hi := -INF
		for song in _songs():
			var lufs := _lufs(song.id, context)
			assert_almost_eq(lufs, float(TARGETS[context]), 0.5, "%s/%s near its target" % [song.id, context])
			lo = minf(lo, lufs)
			hi = maxf(hi, lufs)
		assert_lt(hi - lo, 1.0, "%s: spread across songs %.1f dB" % [context, hi - lo])
