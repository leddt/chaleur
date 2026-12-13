extends GutTest
## Music library validation and the dynamic stem player.

const MusicScript := preload("res://audio/music.gd")


func _song() -> DynamicMusicSong:
	return MusicScript.LIBRARY.find_song(MusicScript.DEFAULT_SONG)


func test_library_default_song_is_valid() -> void:
	var song := _song()
	assert_not_null(song)
	assert_eq(song.validation_errors(), PackedStringArray())


func test_every_context_has_a_mix() -> void:
	for context in MusicScript.CONTEXTS:
		assert_not_null(_song().find_mix(context), "mix for %s" % context)
	assert_has(MusicScript.CONTEXTS, _song().default_context)


func test_stems_are_calibrated_and_bar_aligned() -> void:
	var song := _song()
	assert_almost_eq(song.bar_seconds(), 2.0, 0.0001)
	for stem in song.stems:
		assert_lt(stem.trim_db, 0.0, "%s trimmed (measured, attenuating)" % stem.id)
		assert_almost_eq(stem.stream.get_length(), 16.0, 0.01, "%s is 8 bars" % stem.id)


func test_stingers_exist() -> void:
	for id: StringName in [&"final_lap", &"victory"]:
		assert_not_null(_song().stingers.get(id), "stinger %s" % id)


func test_validation_reports_broken_songs() -> void:
	var song := _song().duplicate() as DynamicMusicSong
	var mix := DynamicMusicMix.new()
	mix.context = &"broken"
	mix.levels = {&"ghost": 1.0}
	song.mixes = song.mixes.duplicate()
	song.mixes.append(mix)
	song.bpm = 97.0  # 16 s is no longer a whole number of bars
	var errors := "\n".join(song.validation_errors())
	assert_string_contains(errors, "unknown stem ghost")
	assert_string_contains(errors, "has no level for stem drums")
	assert_string_contains(errors, "not a whole number of bars")


func test_deck_gains_are_level_times_trim() -> void:
	var deck: MusicDeck = add_child_autofree(MusicDeck.new())
	var song := _song()
	var mix := song.find_mix(&"lobby")
	deck.load_song(song, mix)
	var gains := deck.current_gains()
	for index in song.stems.size():
		var stem := song.stems[index]
		assert_almost_eq(gains[index], mix.level_for(stem.id) * db_to_linear(stem.trim_db), 0.0001)


func test_deck_fades_in_linear_amplitude() -> void:
	var deck: MusicDeck = add_child_autofree(MusicDeck.new())
	var song := _song()
	deck.load_song(song, song.find_mix(&"lobby"))
	var start := deck.current_gains()
	var target := deck.target_gains(song.find_mix(&"race_tense"))
	deck._interpolate(0.5, start, target)
	var mid := deck.current_gains()
	for index in start.size():
		assert_almost_eq(mid[index], (start[index] + target[index]) * 0.5, 0.0001)


func test_set_context_switches_mix_and_keeps_song() -> void:
	var music: Node = add_child_autofree(MusicScript.new())
	music.set_context(&"menu", true)
	assert_eq(music.current_song_id, MusicScript.DEFAULT_SONG)
	music.set_context(&"race_tense", true)
	assert_eq(music.current_context, &"race_tense")
	var deck := MusicDeck.new()
	deck.song = _song()
	var expected := deck.target_gains(_song().find_mix(&"race_tense"))
	deck.free()
	var gains: PackedFloat32Array = music.stem_gains()
	for index in expected.size():
		assert_almost_eq(gains[index], expected[index], 0.0001)
	var wait: float = music.seconds_to_next_bar()
	assert_between(wait, 0.0, _song().bar_seconds())


func test_stingers_need_a_playing_song() -> void:
	var music: Node = add_child_autofree(MusicScript.new())
	assert_false(music.play_stinger(&"final_lap"))
	music.set_context(&"race_calm", true)
	assert_true(music.play_stinger(&"final_lap"))
