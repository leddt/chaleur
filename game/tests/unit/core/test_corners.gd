extends GutTest
## rules-core §5 scenarios 36–45 (corners, spin-out) + DESIGN §2.3/§2.6.

const F := preload("res://tests/support/core_fixture.gd")


## Solo car at `start` with `heat` in the Engine plays `defs`; neutral answers
## to the end of its turn. Returns all events.
func _turn(start: int, defs: Array, heat: int = 6, laps: int = 1, others: Array = []) -> Dictionary:
	var positions: Array = [[start, 0]]
	positions.append_array(others)
	var e := F.staged(positions, laps)
	F.set_heat(e, 0, heat)
	var ids := []
	for i in range(1, positions.size()):
		ids.append(i)
	var evs := F.plan_stay(e, ids)
	evs += F.plan_cards(e, 0, defs).events
	evs += F.run_until_turn(e, 0)
	evs += F.finish_turn(e, 0)
	return {"e": e, "events": evs}


func _corners(evs: Array[Dictionary]) -> Array[Dictionary]:
	return F.of_type(evs, "corner").filter(func(ev: Dictionary) -> bool: return ev["p"] == 0)


func test_36_speed_at_and_over_limit() -> void:
	var at := _turn(2, ["speed_4"])
	var c := _corners(at["events"])
	assert_eq(c.size(), 1)
	assert_eq([c[0]["limit"], c[0]["speed"], c[0]["excess"], c[0]["heat_paid"], c[0]["ok"]], [4, 4, 0, 0, true])
	var over := _turn(0, ["speed_4", "speed_2"])
	var e: RaceEngine = over["e"]
	assert_eq(_corners(over["events"])[0]["heat_paid"], 2)
	assert_eq(e.state.player(0).engine.size(), 4)
	assert_eq(F.def_ids(e, e.state.player(0).discard).count("heat"), 2)


func test_37_boost_counts_for_corner() -> void:
	var e := F.staged([[2, 0]])
	F.set_pile(e, 0, "deck", ["speed_2"])
	F.plan_cards(e, 0, ["speed_3"])
	var evs := e.submit(0, {"type": "boost"}).events + F.finish_turn(e, 0)
	var c := _corners(evs)[0]
	assert_eq(c["speed"], 5)
	assert_eq(c["heat_paid"], 1)


func test_38_two_corners_in_crossing_order() -> void:
	var c := _corners(_turn(4, ["speed_4", "speed_4"], 8)["events"])
	assert_eq(c.map(func(x: Dictionary) -> int: return x["corner_number"]), [1, 2])
	assert_eq(c.map(func(x: Dictionary) -> int: return x["heat_paid"]), [4, 3])


func test_39_spin_out_at_first_corner() -> void:
	var t := _turn(4, ["speed_4", "speed_4"], 2)
	var e: RaceEngine = t["e"]
	var c := _corners(t["events"])
	assert_eq(c.size(), 1, "second corner not checked")
	assert_false(c[0]["ok"])
	assert_eq(c[0]["heat_paid"], 2)
	assert_eq(e.state.player(0).engine.size(), 0)
	assert_eq(e.state.player(0).progress, 5)
	var spin := F.of_type(t["events"], "spin_out")[0]
	assert_eq(spin["back_to"], {"progress": 5, "spot": 0})
	assert_eq(F.of_type(t["events"], "move").back()["cause"], "spin_out")


func test_40_spin_out_stress_by_gear() -> void:
	for pair: Array in [[["speed_4", "speed_4"], 1], [["speed_4", "speed_4", "speed_4"], 2]]:
		var t := _turn(4, pair[0], 0)
		var e: RaceEngine = t["e"]
		var spin := F.of_type(t["events"], "spin_out")[0]
		assert_eq(spin["stress"], pair[1])
		assert_eq(spin["gear_before"], (pair[0] as Array).size())
		assert_eq(e.state.player(0).gear, 1)
		var gear_set := F.of_type(t["events"], "gear_set")[0]
		assert_eq([gear_set["gear"], gear_set["cause"]], [1, "spin_out"])
		assert_eq(e.state.stress_reserve.size(), 37 - 3 - int(pair[1]))


func test_41_spin_out_target_full() -> void:
	var t := _turn(4, ["speed_4", "speed_4"], 0, 1, [[5, 0], [5, 1]])
	assert_eq((t["e"] as RaceEngine).state.player(0).position(), {"progress": 4, "spot": 0})


func test_42_spin_out_across_lap_line_goes_back() -> void:
	var t := _turn(20, ["speed_4", "speed_4"], 0, 2)
	var e: RaceEngine = t["e"]
	assert_eq(e.state.player(0).progress, 21, "same lap as the crossing, not ahead")
	var laps := F.of_type(t["events"], "lap").map(func(ev: Dictionary) -> int: return ev["lap"])
	assert_eq(laps, [2, 1])


func test_43_spin_before_finish_is_not_finished() -> void:
	var t := _turn(20, ["speed_4", "speed_4", "speed_4", "speed_4"], 6)
	var e: RaceEngine = t["e"]
	var c := _corners(t["events"])
	assert_eq(c.size(), 1)
	assert_eq(c[0]["corner_number"], 4)
	assert_false(c[0]["ok"])
	assert_eq(e.state.player(0).progress, 21)
	assert_false(e.state.player(0).finished)
	assert_eq(F.of_type(t["events"], "finish_crossed").size(), 0)


func test_44_corners_after_finish_ignored() -> void:
	var t := _turn(22, ["speed_4", "speed_4", "speed_4"], 0)
	var e: RaceEngine = t["e"]
	assert_eq(_corners(t["events"]).size(), 0)
	assert_has(F.steps(t["events"], 0), ["CORNER", "skipped", "no_corner"])
	assert_true(e.state.player(0).finished)
	assert_eq(F.of_type(t["events"], "finish_crossed").size(), 1)


func test_45_blocked_behind_line_not_checked() -> void:
	var t := _turn(0, ["speed_4", "speed_2"], 0, 1, [[6, 0], [6, 1]])
	var e: RaceEngine = t["e"]
	assert_eq(e.state.player(0).progress, 5)
	assert_eq(_corners(t["events"]).size(), 0)
	assert_has(F.steps(t["events"], 0), ["CORNER", "skipped", "no_corner"])


func test_crossed_again_after_block_counts_once() -> void:
	var e := F.staged([[0, 0], [6, 0], [6, 1]])
	F.set_pile(e, 0, "deck", ["speed_2"])
	F.plan_stay(e, [1, 2])
	F.plan_cards(e, 0, ["speed_4", "speed_2"])
	F.run_until_turn(e, 0)
	assert_eq(e.state.player(0).progress, 5)
	var evs := e.submit(0, {"type": "boost"}).events + F.finish_turn(e, 0)
	var c := _corners(evs)
	assert_eq(c.size(), 1)
	assert_eq(c[0]["speed"], 8)
