extends GutTest
## Session.start_local validation, config sync, entry routes, end / abandon.

const F := preload("res://tests/unit/session/session_fixture.gd")


func test_start_local_builds_the_race() -> void:
	var s := F.make_session(self)
	var cfg := F.config(0, 5)
	assert_true(s.start_local(cfg, F.TRACK, F.bots(3)), s.last_error)
	assert_eq(s.last_error, "")
	assert_true(s.has_match())
	assert_true(s.is_active())
	assert_eq(s.phase(), RacePhase.PLAN)
	assert_eq(s.entry_route(), &"race")
	assert_eq(s.track_id, F.TRACK)
	assert_not_null(s.track_model())
	assert_eq(s.names(), ["Bot0", "Bot1", "Bot2"] as Array[String])
	assert_eq(s.config().laps, s.track_model().default_laps, "laps 0 = track default")
	assert_eq(s.local_humans().size(), 0)
	assert_eq(s.waiting_for().size(), 3)
	assert_true(s.bots_pending())
	assert_gt(s.journal().size(), 0, "setup events published")


func test_config_players_follow_seats_and_keep_handicaps() -> void:
	var s := F.make_session(self)
	var cfg := RaceConfig.make(["x", "y"], 1, 3)
	cfg.players[1]["handicap"] = 2
	var seats: Array[SeatInfo] = [SeatInfo.human("Léa", 0), SeatInfo.bot("Max", 1)]
	assert_true(s.start_local(cfg, F.TRACK, seats))
	assert_eq(s.config().players[0]["name"], "Léa")
	assert_eq(s.config().players[1]["handicap"], 2)
	var snap := s.public_snapshot()
	assert_eq(int(snap["players"][0]["engine"]) - int(snap["players"][1]["engine"]), 2, "handicap applied")
	assert_false(snap.has("me"), "public snapshot has no hand")
	assert_eq(cfg.players[0]["name"], "x", "caller's config untouched")


func test_start_local_errors() -> void:
	var s := F.make_session(self)
	assert_false(s.start_local(F.config(), "no_such_track", F.bots(2)))
	assert_eq(s.last_error, "track")
	assert_false(s.start_local(F.config(), F.TRACK, [] as Array[SeatInfo]))
	assert_eq(s.last_error, "player_count")
	assert_false(s.start_local(F.config(), F.TRACK, F.bots(7)))
	assert_eq(s.last_error, "player_count")
	var remote: Array[SeatInfo] = [SeatInfo.make("R", 0, SeatInfo.Kind.REMOTE)]
	assert_false(s.start_local(F.config(), F.TRACK, remote))
	assert_eq(s.last_error, "remote_seat")
	var cfg := F.config(1, 1, "draft")
	cfg.garage["regular"] = false
	assert_false(s.start_local(cfg, F.TRACK, F.bots(2)))
	assert_eq(s.last_error, "garage_pool")
	var sized := RaceConfig.make(["a", "b", "c"], 1, 1)
	assert_false(s.start_local(sized, F.TRACK, F.bots(2)))
	assert_eq(s.last_error, "player_count")
	assert_false(s.has_match())
	assert_eq(s.entry_route(), &"main_menu")
	assert_false(s.submit(0, {"type": "end_react"}).ok)
	assert_eq(s.submit(0, {"type": "end_react"}).reason, &"no_match")
	for key in ["track", "player_count", "remote_seat", "garage_pool", "no_match", "no_save", "save_invalid"]:
		assert_true(Txt.has_reason(key), "Txt reason for " + key)


func test_entry_route_follows_the_garage_then_race_then_results() -> void:
	var s := F.make_session(self)
	var phases: Array[String] = []
	s.phase_changed.connect(func(ph: String) -> void: phases.append(ph))
	assert_true(s.start_local(F.config(1, 9, "draft"), F.TRACK, F.bots(2)))
	assert_eq(s.phase(), RacePhase.DRAFT)
	assert_eq(s.entry_route(), &"garage")
	while s.phase() == RacePhase.DRAFT and s.pump():
		pass
	assert_eq(s.phase(), RacePhase.GARAGE_REVIEW)
	assert_eq(s.entry_route(), &"garage")
	assert_true(s.pump(), "both bots ready in one beat")
	assert_eq(s.phase(), RacePhase.PLAN)
	assert_eq(s.entry_route(), &"race")
	s.run_bots()
	assert_eq(s.phase(), RacePhase.FINISHED)
	assert_eq(s.entry_route(), &"results")
	assert_true(s.is_finished())
	assert_false(s.is_active())
	assert_eq(phases.slice(0, 2), [RacePhase.GARAGE_REVIEW, RacePhase.PLAN] as Array[String])
	assert_true(RacePhase.RESOLVE in phases)
	assert_eq(phases.back(), RacePhase.FINISHED)


func test_end_match_and_restart() -> void:
	var s := F.make_session(self)
	assert_false(s.restart(), "nothing to restart")
	assert_true(s.start_local(F.config(1, 4), F.TRACK, F.bots(2)))
	s.end_match()
	assert_false(s.has_match())
	assert_eq(s.phase(), "")
	assert_true(s.restart(77), "same setup, new seed")
	assert_eq(s.config().seed, 77)
	assert_eq(s.seats.size(), 2)
	s.abandon()
	assert_false(s.has_match())
