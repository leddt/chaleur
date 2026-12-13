extends GutTest
## rules-core §5 scenarios 20–23 (turn order, Adrenaline).

const F := preload("res://tests/support/core_fixture.gd")


func test_20_order_and_frozen() -> void:
	var e := F.staged([[3, 1], [3, 0], [5, 0]])
	assert_eq(e.state.turn_order, [2, 1, 0])
	F.plan_stay(e, [2, 0])
	var evs := F.plan_cards(e, 1, ["speed_4", "speed_4", "speed_4"]).events
	evs += F.run_until_turn(e, -1)
	var started := F.of_type(evs, "turn_started").map(func(ev: Dictionary) -> int: return ev["p"])
	assert_eq(started, [2, 1, 0], "order frozen although car 1 overtook")
	assert_eq(F.of_type(evs, "plans_revealed")[0]["order"], [2, 1, 0])


func test_21_adrenaline_count_by_starters() -> void:
	var four := F.engine(4)
	assert_eq(four.state.adrenaline, four.state.turn_order.slice(3))
	var five := F.engine(5)
	assert_eq(five.state.adrenaline, five.state.turn_order.slice(3))
	assert_eq(F.engine(1).state.adrenaline, [0], "solo car is last")


func test_22_started_with_five_keeps_two() -> void:
	var e := F.engine(5)
	for p in [0, 1]:
		e.state.player(p).finished = true
		e.state.player(p).rank = p + 1
	F.restart_round(e)
	assert_eq(e.state.turn_order.size(), 3)
	assert_eq(e.state.adrenaline.size(), 2)


func _adrenaline_turn(boost_first: bool) -> Array[Dictionary]:
	var e := F.staged([[2, 0]])
	F.set_pile(e, 0, "deck", ["speed_2", "speed_1"])
	F.set_heat(e, 0, 6)
	var evs := F.plan_cards(e, 0, ["speed_3"]).events
	assert_eq(e.options(0)["actions"]["cooldown"]["max"], 4, "gear 1 (3) + Adrenaline (1)")
	var order := [{"type": "boost"}, {"type": "adrenaline"}]
	if not boost_first:
		order.reverse()
	for cmd: Dictionary in order:
		var r := e.submit(0, cmd)
		assert_true(r.ok, str(cmd))
		evs += r.events
	assert_eq(e.check(0, {"type": "adrenaline"}).reason, &"adrenaline_used")
	assert_eq(e.state.player(0).progress, 8, "3 + 2 + 1")
	evs += F.finish_turn(e, 0)
	return evs


func test_23_adrenaline_speed_and_cooldown() -> void:
	for boost_first in [true, false]:
		var evs := _adrenaline_turn(boost_first)
		var corner := F.of_type(evs, "corner")[0]
		assert_eq(corner["speed"], 6, "Adrenaline counts for corners")
		assert_eq(corner["heat_paid"], 2)
		assert_eq(F.of_type(evs, "adrenaline_used").size(), 1)


func test_23b_adrenaline_not_carried_over() -> void:
	var e := F.staged([[5, 0], [0, 0]])
	assert_eq(e.state.adrenaline, [1])
	F.plan_stay(e, [0])
	F.plan_cards(e, 1, ["speed_4", "speed_4"])
	F.run_until_turn(e, -1)
	assert_eq(e.state.round_number, 2)
	assert_eq(e.state.adrenaline, [0], "the new last car gets it")
