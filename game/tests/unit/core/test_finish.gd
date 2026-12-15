extends GutTest
## rules-core §5 scenarios 50–56 (finish line, ranking, Hall of Fame).

const F := preload("res://tests/support/core_fixture.gd")


func _ranks(evs: Array[Dictionary]) -> Array:
	var out := []
	for ev in F.of_type(evs, "ranks"):
		for r: Dictionary in ev["ranks"]:
			out.append([r["p"], r["rank"]])
	return out


func test_50_single_finisher_leaves_the_board() -> void:
	var e := F.staged([[22, 0], [10, 0]])
	F.plan_cards(e, 0, ["speed_4"])
	F.plan_cards(e, 1, ["speed_1"])
	var evs := F.run_until_turn(e, -1)
	assert_eq(_ranks(evs), [[0, 1]])
	var p0 := e.state.player(0)
	assert_eq(p0.rank, 1)
	assert_false(p0.on_board())
	assert_eq(e.state.turn_order, [1], "skipped in later rounds")
	assert_eq(e.state.hall_of_fame, [0])
	# The ghost no longer blocks: car 1 lands on space 2 (lap 2) with spot 0.
	e.state.player(1).progress = 24
	F.plan_cards(e, 1, ["speed_2"])
	assert_eq(e.state.player(1).position(), {"progress": 26, "spot": 0})


func test_51_further_past_line_ranks_first() -> void:
	var e := F.staged([[22, 0], [21, 0]])
	F.plan_cards(e, 0, ["speed_2"])
	F.plan_cards(e, 1, ["speed_4", "speed_4"])
	var evs := F.run_until_turn(e, -1)
	assert_eq(_ranks(evs), [[1, 1], [0, 2]])


func test_52_same_space_race_line_wins() -> void:
	var e := F.staged([[22, 0], [21, 0]])
	F.plan_cards(e, 0, ["speed_4"])
	F.plan_cards(e, 1, ["speed_4", "speed_1"])
	var evs := F.run_until_turn(e, -1)
	assert_eq(e.state.player(1).position(), {"progress": 26, "spot": 1})
	assert_eq(_ranks(evs), [[0, 1], [1, 2]])


func test_53_boost_and_adrenaline_after_crossing() -> void:
	var e := F.staged([[30, 0], [22, 0]])
	F.set_pile(e, 1, "deck", ["speed_4"])
	F.set_heat(e, 1, 1)
	F.plan_stay(e, [0])
	F.plan_cards(e, 1, ["speed_4"])
	F.run_until_turn(e, 1)
	assert_true(e.submit(1, {"type": "boost"}).ok)
	assert_true(e.submit(1, {"type": "adrenaline"}).ok)
	var evs := F.finish_turn(e, 1)
	assert_eq(e.state.player(1).progress, 31, "26 + 4 + 1, crossing C1 of the next lap")
	assert_eq(F.of_type(evs, "corner").size(), 0, "no corner Heat after the finish line")
	assert_eq(_ranks(evs), [[1, 1], [0, 2]], "Boost + Adrenaline took car 1 past car 0")


func test_54_earlier_round_always_ranks_higher() -> void:
	var e := F.staged([[22, 0], [10, 0]])
	F.plan_cards(e, 0, ["speed_2"])
	F.plan_cards(e, 1, ["speed_1"])
	F.run_until_turn(e, -1)
	e.state.player(1).progress = 22
	e.state.player(1).gear = 4
	var evs := F.plan_cards(e, 1, ["speed_4", "speed_4", "speed_4", "speed_4"]).events
	evs += F.run_until_turn(e, -1)
	assert_eq(_ranks(evs), [[1, 2]])
	assert_eq(e.state.hall_of_fame, [0, 1])


func test_55_race_ends_when_all_finished() -> void:
	var e := F.staged([[22, 0], [10, 0]])
	F.plan_cards(e, 0, ["speed_2"])
	F.plan_cards(e, 1, ["speed_1"])
	F.run_until_turn(e, -1)
	assert_eq(e.state.phase, RacePhase.PLAN, "not over while a car races")
	e.state.player(1).progress = 23
	var evs := F.plan_cards(e, 1, ["speed_1"]).events + F.run_until_turn(e, -1)
	assert_eq(e.state.phase, RacePhase.FINISHED)
	assert_eq(F.of_type(evs, "race_finished")[0]["ranking"], [0, 1])
	assert_eq(e.pending_players(), [])
	assert_eq(e.check(0, {"type": "plan"}).reason, &"race_finished")


func test_56_multi_lap() -> void:
	var e := F.staged([[22, 0]], 2)
	var evs := F.plan_cards(e, 0, ["speed_4"]).events + F.finish_turn(e, 0)
	assert_false(e.state.player(0).finished)
	assert_eq(F.of_type(evs, "lap")[0]["lap"], 2)
	e.state.player(0).progress = 27
	e.state.player(0).gear = 2
	evs = F.plan_cards(e, 0, ["speed_4", "speed_2"]).events + F.finish_turn(e, 0)
	var corner := F.of_type(evs, "corner")[0]
	assert_eq([corner["corner_number"], corner["heat_paid"]], [1, 2], "lap 2 corners are checked")
