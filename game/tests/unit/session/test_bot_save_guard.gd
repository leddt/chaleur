extends GutTest
## Review (wave 2): an all-bot match must never touch the player's save
## (session/README.md: "all-bot demos never touch the save"). Today a finished
## all-bot race deletes whatever save exists (Session._publish on
## race_finished, Session.end_match when finished), so `--demo-race`,
## `--scene=results` (MockMatch.ensure_finished) and the race screen tests
## wipe the player's saved hot-seat race.

const F := preload("res://tests/unit/session/session_fixture.gd")


func after_each() -> void:
	F.SaveStore.new(F.SAVE_PATH).delete()


func _player_save(s: Node) -> void:
	# A real save of another (human) match, left on disk.
	assert_true(s.start_local(F.config(1, 5), F.TRACK, F.hotseat()))
	assert_true(s.save_store.exists(), "human match saved")
	s.end_match()
	assert_true(s.save_store.exists(), "unfinished save kept")


func test_finishing_an_all_bot_race_keeps_the_players_save() -> void:
	var s := F.make_session(self)
	_player_save(s)
	s.auto_pump = true
	assert_true(s.start_local(F.config(1, 17), F.TRACK, F.bots(3)))
	assert_true(s.is_finished(), "all-bot race ran to the end")
	assert_true(s.save_store.exists(), "all-bot race must not delete the player's save")


func test_end_match_of_a_finished_all_bot_race_keeps_the_players_save() -> void:
	var s := F.make_session(self)
	_player_save(s)
	s.auto_pump = true
	assert_true(s.start_local(F.config(1, 18), F.TRACK, F.bots(3)))
	# Put the save back in case the finish already removed it; end_match must not.
	s.auto_pump = false
	var store_path: String = s.save_store.path
	if not s.save_store.exists():
		s.save_store.write({"track_id": F.TRACK, "snapshot": {}, "seats": []})
	s.end_match()
	assert_true(FileAccess.file_exists(store_path), "end_match of an all-bot race must not delete the save")
