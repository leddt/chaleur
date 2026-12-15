extends GutTest
## Bot pacing: pump beats, run_bots, auto_pump, match_ended, stats.

const F := preload("res://tests/unit/session/session_fixture.gd")


func test_pump_plans_all_bots_in_one_beat() -> void:
	var s := F.make_session(self)
	assert_true(s.start_local(F.config(1, 21), F.TRACK, F.bots(4)))
	var batches: Array[int] = []
	s.events_published.connect(func(evs: Array[Dictionary]) -> void: batches.append(evs.size()))
	assert_true(s.pump())
	assert_eq(s.phase(), RacePhase.RESOLVE, "4 plans in one beat reveal the round")
	assert_eq(batches.size(), 4, "one batch per command")
	var before := s.journal().size()
	assert_true(s.pump())
	assert_eq(s.phase(), RacePhase.RESOLVE)
	assert_gt(s.journal().size(), before)


func test_four_bot_race_runs_to_the_finish_beat_by_beat() -> void:
	var s := F.make_session(self)
	var ended: Array = []
	var snapshots := [0]
	s.match_ended.connect(func(r: Array[int]) -> void: ended.append(r))
	s.snapshot_changed.connect(func(_snap: Dictionary) -> void: snapshots[0] += 1)
	assert_true(s.start_local(F.config(1, 8), F.TRACK, F.bots(4)))
	var beats := 0
	while s.bots_pending() and beats < 5000:
		assert_true(s.pump())
		beats += 1
	assert_true(s.is_finished(), "finished after %d beats" % beats)
	assert_false(s.pump(), "nothing left to do")
	assert_eq(ended.size(), 1)
	assert_eq(s.ranking().size(), 4)
	assert_eq(ended[0], s.ranking())
	assert_eq(snapshots[0], beats + 1, "one public snapshot per beat (+ start)")
	assert_false(s.save_store.exists(), "all-bot races never save")
	_assert_stats_sane(s)


func test_auto_pump_runs_headless() -> void:
	var s := F.make_session(self)
	s.auto_pump = true
	var ended := [false]
	s.match_ended.connect(func(_r: Array[int]) -> void: ended[0] = true)
	assert_true(s.start_local(F.config(1, 30, "quick"), F.TRACK, F.bots(3)))
	assert_true(s.is_finished())
	assert_true(ended[0])
	assert_eq(s.entry_route(), &"results")


func test_auto_pump_stops_on_a_human() -> void:
	var s := F.make_session(self)
	s.auto_pump = true
	assert_true(s.start_local(F.config(1, 31), F.TRACK, F.hotseat()))
	assert_false(s.bots_pending())
	assert_eq(s.waiting_for_local_humans(), [0, 2] as Array[int])
	assert_true(s.public_snapshot()["players"][1]["planned"], "bots planned at once")
	F.play_humans(s)
	assert_true(s.waiting_for_local_humans().size() > 0 or s.is_finished())
	assert_false(s.bots_pending(), "auto_pump drained the bots")


func test_hotseat_race_finishes_with_humans_and_bots() -> void:
	var s := F.make_session(self)
	s.autosave = false
	assert_true(s.start_local(F.config(1, 12, "draft"), F.TRACK, F.hotseat()))
	F.drive(s)
	assert_true(s.is_finished())
	assert_eq(s.ranking().size(), 4)
	_assert_stats_sane(s)


func _assert_stats_sane(s: Node) -> void:
	var stats: Array[Dictionary] = s.stats()
	assert_eq(stats.size(), s.seats.size())
	var total_spaces := 0
	for p in stats.size():
		var st := stats[p]
		for key: String in F.SessionScript.MatchStats.KEYS:
			assert_true(st.has(key), key)
			assert_true(int(st[key]) >= 0, "%s >= 0" % key)
		assert_gt(int(st["max_speed"]), 0, "p%d moved" % p)
		assert_true(int(st["max_speed"]) <= 40)
		assert_true(int(st["corners_passed"]) >= int(st["corners_clean"]))
		assert_eq(int(st["heat_paid"]), int(st["heat_corner"]) + int(st["heat_shift"]) + int(st["heat_boost"]) + int(st["heat_upgrade"]))
		assert_true(int(st["stress_taken"]) >= 0)
		total_spaces += int(st["spaces"])
		assert_eq(int(st["spin_outs"]), int(s.public_snapshot()["players"][p]["stats"]["spin_outs"]), "spin-outs match engine")
		assert_eq(int(st["boosts"]), int(s.public_snapshot()["players"][p]["stats"]["boosts"]), "boosts match engine")
		assert_eq(int(st["slipstreams"]), int(s.public_snapshot()["players"][p]["stats"]["slipstreams"]), "slipstreams match engine")
		assert_eq(int(st["max_speed"]), int(s.public_snapshot()["players"][p]["stats"]["max_speed"]), "max speed matches engine")
	assert_gt(total_spaces, s.track_model().space_count() * s.seats.size() / 2)
