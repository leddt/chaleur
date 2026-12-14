extends GutTest
## The race plays its track's song: built-in songs, calm at the start, an
## instant all-bot race never pumps the mix, podium at the end; race-side
## screens (Options from the race, Garage, results) keep the race's song.

const RaceScene := preload("res://ui/screens/race.tscn")
const ScreenMusic := preload("res://ui/screens/common/screen_music.gd")
const F := preload("res://tests/unit/session/session_fixture.gd")
const SettingsScene := preload("res://ui/screens/settings.tscn")
const GarageScene := preload("res://ui/screens/garage.tscn")
const ResultsScene := preload("res://ui/screens/results.tscn")
const MockMatch := preload("res://ui/screens/common/mock_match.gd")

var _screen: Node
var _over := false


func before_each() -> void:
	_over = false
	Session.autosave = false
	Music.shutdown()


func after_each() -> void:
	if is_instance_valid(_screen):
		_screen.queue_free()
	_screen = null
	Session.end_match()
	Session.autosave = true
	Music.shutdown()
	# Let the audio thread drop the stopped playbacks (else the last test's
	# stems are reported as leaked when GUT quits).
	await wait_seconds(Music.QUIT_DRAIN_SECONDS)


func _open() -> Node:
	_screen = RaceScene.instantiate()
	add_child(_screen)
	_screen.director.pace = 0.0
	_screen.race_over_handler = func() -> void: _over = true
	return _screen


func test_race_plays_the_track_song_calm_and_instant_bots_never_pump() -> void:
	assert_true(Session.start_local(F.config(1, 17), "limoilou", F.bots(3)))
	assert_eq(ScreenMusic.race_song(), &"reel_du_pilote")
	var screen := _open()
	assert_eq(Music.current_song_id, &"reel_du_pilote")
	assert_eq(Music.current_context, &"race_calm")
	var seen := {}
	var start := Time.get_ticks_msec()
	while not _over and Time.get_ticks_msec() - start < 90000:
		seen[Music.current_context] = true
		await wait_physics_frames(5)
	assert_true(_over, "race over reached")
	assert_false(seen.has(&"race_tense"), "instant bot turns do not pump the music")
	assert_eq(screen.flow.mood.current, &"podium")
	assert_eq(Music.current_song_id, &"reel_du_pilote", "same song to the end")


func test_race_side_screens_keep_the_race_song() -> void:
	assert_true(Session.start_local(F.config(1, 5), "orsainville", F.bots(2)))
	assert_eq(ScreenMusic.race_song(), &"grille_de_depart")
	Session.end_match()
	assert_eq(ScreenMusic.race_song(), MusicCatalog.MAIN_THEME, "no match: the main theme")


func test_menus_play_the_main_theme() -> void:
	Music.request(&"grille_de_depart", &"podium", true)
	ScreenMusic.play(MusicCatalog.MAIN_THEME, &"menu")
	assert_eq(Music.current_song_id, MusicCatalog.MAIN_THEME)
	ScreenMusic.play(&"", &"lobby")
	assert_eq(Music.current_song_id, MusicCatalog.MAIN_THEME, "an empty song keeps the current one")
	assert_eq(Music.current_context, &"lobby")


func test_options_from_the_race_keep_its_song_and_the_race_context_returns() -> void:
	assert_true(Session.start_local(F.config(1, 5), "orsainville", F.hotseat()))  # humans: stays at the plan
	_open()
	assert_eq(Music.current_song_id, &"grille_de_depart")
	assert_eq(Music.current_context, &"race_calm")
	_screen.queue_free()
	await wait_physics_frames(1)
	var settings: Node = add_child_autofree(SettingsScene.instantiate())
	await wait_physics_frames(1)
	assert_eq(Music.current_song_id, &"grille_de_depart", "Options keep the race's song")
	settings.queue_free()
	await wait_physics_frames(1)
	_open()
	assert_eq(Music.current_song_id, &"grille_de_depart")
	assert_eq(Music.current_context, &"race_calm", "back in the race: its context returns")


func test_garage_and_results_open_with_the_match_song() -> void:
	Session.end_match()
	MockMatch.ensure_draft()
	var song := ScreenMusic.race_song()
	var garage: Node = add_child_autofree(GarageScene.instantiate())
	await wait_physics_frames(1)
	assert_eq(Music.current_song_id, song, "Garage: the match's track song")
	assert_eq(Music.current_context, &"garage")
	garage.queue_free()
	await wait_physics_frames(1)
	Session.end_match()
	var results: Node = add_child_autofree(ResultsScene.instantiate())
	await wait_physics_frames(1)
	assert_ne(Music.current_song_id, MusicCatalog.MAIN_THEME, "results without a match: the mock race's song")
	assert_eq(Music.current_song_id, ScreenMusic.race_song())
	assert_eq(Music.current_context, &"podium")
	results.queue_free()
