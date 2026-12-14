extends GutTest
## Music library validation and the dynamic stem player.

const MusicScript := preload("res://audio/music.gd")


func _song() -> DynamicMusicSong:
	return MusicScript.LIBRARY.find_song(&"coop")


func test_default_song_is_the_main_theme() -> void:
	assert_eq(MusicScript.DEFAULT_SONG, MusicCatalog.MAIN_THEME)


func test_coop_stems_are_calibrated_and_bar_aligned() -> void:
	var song := _song()
	assert_almost_eq(song.bar_seconds(), 2.0, 0.0001)
	for stem in song.stems:
		assert_lt(stem.trim_db, 0.0, "%s trimmed (measured, attenuating)" % stem.id)
		assert_almost_eq(stem.stream.get_length(), 16.0, 0.01, "%s is 8 bars" % stem.id)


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
	var main := MusicScript.LIBRARY.find_song(MusicScript.DEFAULT_SONG)
	var deck := MusicDeck.new()
	deck.song = main
	var expected := deck.target_gains(main.find_mix(&"race_tense"))
	deck.free()
	var gains: PackedFloat32Array = music.stem_gains()
	for index in expected.size():
		assert_almost_eq(gains[index], expected[index], 0.0001)
	var wait: float = music.seconds_to_next_bar()
	assert_between(wait, 0.0, main.bar_seconds())


func test_stingers_need_a_playing_song() -> void:
	var music: Node = add_child_autofree(MusicScript.new())
	assert_false(music.play_stinger(&"final_lap"))
	music.set_context(&"race_calm", true)
	assert_true(music.play_stinger(&"final_lap"))


func test_song_switch_waits_for_the_bar_and_keeps_the_last_request() -> void:
	var music: Node = add_child_autofree(MusicScript.new())
	music.request(&"ligne_droite", &"menu", true)
	music.request(&"paddock_74", &"lobby")
	assert_eq(music.current_song_id, &"paddock_74", "the request is what counts")
	music.set_context(&"race_calm")
	assert_eq(music._pending_context, &"race_calm", "a context change while pending goes to the new song")
	music._start_pending(music._song_generation)
	assert_eq(music._decks[music._active].song.id, &"paddock_74")
	assert_eq(music.current_context, &"race_calm")
	music.request(&"reel_du_pilote", &"menu")
	music.request(&"paddock_74", &"podium")
	assert_null(music._pending, "back to the song still heard: switch cancelled")
	assert_eq(music.current_context, &"podium")
	assert_eq(music.current_song_id, &"paddock_74")


func test_song_switch_really_happens_on_the_next_bar() -> void:
	var music: Node = add_child_autofree(MusicScript.new())
	music.request(&"coop", &"menu", true)
	await wait_physics_frames(2)
	music.request(&"paddock_74", &"lobby")
	assert_eq(music._decks[music._active].song.id, &"coop", "still the old song until the bar line")
	await wait_seconds(music.seconds_to_next_bar() + 0.2)
	assert_eq(music._decks[music._active].song.id, &"paddock_74", "switched on the bar")
	assert_eq(music.current_context, &"lobby")
	music.shutdown()


func test_stinger_ducks_the_music_then_releases() -> void:
	var music: Node = add_child_autofree(MusicScript.new())
	music.request(&"coop", &"final_lap", true)
	music._scheduled_stinger = music._decks[music._active].song.stingers[&"final_lap"]
	music._stinger_generation += 1
	music._start_stinger(music._stinger_generation)
	await wait_seconds(MusicScript.STINGER_DUCK_ATTACK + 0.1)
	assert_almost_eq(music._decks[music._active].duck_db, MusicScript.STINGER_DUCK_DB, 0.01, "ducked under the stinger")
	assert_null(music._scheduled_stinger, "the timer callback holds no stream")
	music.shutdown()
	assert_eq(music._duck_db, 0.0, "shutdown releases the duck")


func test_a_stinger_during_a_pending_switch_comes_from_the_new_song() -> void:
	var music: Node = add_child_autofree(MusicScript.new())
	music.request(&"coop", &"menu", true)
	await wait_physics_frames(2)
	music.request(&"reel_du_pilote", &"race_tense")
	if music._pending == null:
		pass_test("the bar line was immediate: nothing pending to check")
		return
	assert_true(music.play_stinger(&"final_lap"))
	var expected: AudioStream = music._pending.stingers[&"final_lap"]
	assert_eq(music._scheduled_stinger, expected, "the incoming song's stinger (its key and tempo)")
	music.shutdown()
	assert_null(music._scheduled_stinger)


func test_scheduled_stinger_is_dropped_at_shutdown() -> void:
	var music: Node = add_child_autofree(MusicScript.new())
	music.request(&"coop", &"menu", true)
	music.play_stinger(&"victory")
	music.shutdown()
	assert_null(music._scheduled_stinger)
	assert_null(music._stinger_player.stream)
