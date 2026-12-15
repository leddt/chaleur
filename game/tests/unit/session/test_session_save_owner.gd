extends GutTest
## Save ownership: only the match that wrote or loaded the save may delete it.

const F := preload("res://tests/unit/session/session_fixture.gd")


func after_each() -> void:
	F.SaveStore.new(F.SAVE_PATH).delete()


func _player_save(s: Node) -> void:
	assert_true(s.start_local(F.config(1, 5), F.TRACK, F.hotseat()))
	s.end_match()
	assert_true(s.has_save(), "unfinished human race saved")


func test_throwaway_human_match_never_writes_the_save() -> void:
	var s := F.make_session(self)
	assert_true(s.start_local(F.config(1, 6), F.TRACK, F.hotseat(), false))
	F.drive(s, 40)
	assert_false(s.save_store.exists(), "persist=false: nothing written")


func test_throwaway_match_keeps_the_players_save_and_restart_keeps_the_flag() -> void:
	var s := F.make_session(self)
	_player_save(s)
	var before: Dictionary = s.save_summary()
	assert_true(s.start_local(F.config(1, 7), "orsainville", F.hotseat(), false))
	F.drive(s, 30)
	assert_true(s.restart(8))
	F.drive(s, 30)
	assert_eq(s.save_summary().get("track_id"), before.get("track_id"))
	assert_eq(s.save_summary().get("saved_at"), before.get("saved_at"))


func test_abandon_of_an_all_bot_match_keeps_the_players_save() -> void:
	var s := F.make_session(self)
	_player_save(s)
	assert_true(s.start_local(F.config(1, 9), F.TRACK, F.bots(3)))
	s.abandon()
	assert_true(s.has_save())
	s.abandon()  # no match open: explicit discard
	assert_false(s.has_save())


func test_resumed_race_owns_and_deletes_its_save_when_finished() -> void:
	var s := F.make_session(self)
	_player_save(s)
	assert_true(s.resume())
	F.drive(s)
	assert_true(s.is_finished())
	assert_false(s.save_store.exists(), "finished resumed race deletes its save")


func test_finished_human_race_deletes_its_own_save() -> void:
	var s := F.make_session(self)
	assert_true(s.start_local(F.config(1, 10), F.TRACK, F.hotseat()))
	assert_true(s.save_store.exists())
	F.drive(s)
	assert_true(s.is_finished())
	assert_false(s.save_store.exists())


func test_preview_move_passes_slip_boost_through() -> void:
	var s := F.make_session(self)
	assert_true(s.start_local(F.config(1, 12), F.TRACK, F.bots(2)))
	var engine: RaceEngine = s._backend.engine
	for boost in [-1, 0, 1, 2]:
		assert_eq(s.preview_move(0, 0, true, boost), engine.preview_move(0, 0, true, boost), "boost %d" % boost)
