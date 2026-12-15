extends GutTest
## rules-core §5 scenarios 1–5 (setup).

const F := preload("res://tests/support/core_fixture.gd")


func _all_cards(e: RaceEngine, p: int) -> Array[String]:
	var ps := e.state.player(p)
	return F.def_ids(e, ps.hand + ps.deck)


func test_01_four_player_setup() -> void:
	var e := F.engine(4)
	for p in 4:
		var ps := e.state.player(p)
		assert_eq(ps.hand.size(), 7, "hand")
		assert_eq(ps.deck.size(), 11, "deck")
		assert_eq(ps.engine.size(), 6, "engine")
		assert_eq(ps.gear, 1, "gear")
		var defs := _all_cards(e, p)
		assert_eq(defs.size(), 18)
		for v in ["speed_1", "speed_2", "speed_3", "speed_4"]:
			assert_eq(defs.count(v), 3, v)
		assert_eq(defs.count("stress"), 3)
		for s in CardDb.STARTER_IDS:
			assert_eq(defs.count(s), 1, s)


func test_02_track_heat_and_stress() -> void:
	var t := F.track()
	t.start_heat = 7
	t.start_stress = 4
	var e := RaceEngine.create(RaceConfig.make(["A", "B"]), t)
	var ps := e.state.player(0)
	assert_eq(ps.engine.size(), 7)
	assert_eq(ps.hand.size() + ps.deck.size(), 19)
	assert_eq(_all_cards(e, 0).count("stress"), 4)


func test_03_stress_reserve() -> void:
	for n in [1, 4, 6]:
		assert_eq(F.engine(n).state.stress_reserve.size(), 37 - 3 * n, "players %d" % n)


func test_04_grid_is_seeded_and_two_per_row() -> void:
	var a := F.engine(5, 1, 42)
	var b := F.engine(5, 1, 42)
	assert_eq(a.state.grid_order, b.state.grid_order, "same seed, same grid")
	var orders := {}
	for s in range(1, 30):
		orders[str(F.engine(5, 1, s).state.grid_order)] = true
	assert_gt(orders.size(), 1, "grid is random across seeds")
	var expected := [[-1, 0], [-1, 1], [-2, 0], [-2, 1], [-3, 0]]
	for i in 5:
		var ps := a.state.player(a.state.grid_order[i])
		assert_eq([ps.progress, ps.spot], expected[i], "grid slot %d" % i)
	assert_eq(a.state.turn_order, a.state.grid_order, "round 1 order = grid order")


func test_05_handicap_removes_heat() -> void:
	var c := RaceConfig.make(["A", "B"])
	c.players[1]["handicap"] = 2
	var e := RaceEngine.create(c, F.track())
	assert_eq(e.state.player(0).engine.size(), 6)
	assert_eq(e.state.player(1).engine.size(), 4)


func test_invalid_configs_rejected() -> void:
	assert_null(RaceEngine.create(RaceConfig.make([]), F.track()))
	assert_null(RaceEngine.create(RaceConfig.make(["1", "2", "3", "4", "5", "6", "7"]), F.track()))
	assert_eq(RaceEngine.config_error(RaceConfig.make([]), F.track()), "player_count")
	assert_not_null(RaceEngine.create(RaceConfig.make(["solo"]), F.track()), "solo race allowed")


func test_garage_enabled_removes_starters() -> void:
	var c := RaceConfig.make(["A"])
	c.garage["enabled"] = true
	var e := RaceEngine.create(c, F.track())
	var defs := _all_cards(e, 0)
	assert_eq(defs.size(), 15)
	for s in CardDb.STARTER_IDS:
		assert_false(s in defs)
