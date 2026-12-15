extends GutTest
## rules-core §5 scenarios 12–19 (reveal, Stress, movement, blocking).

const F := preload("res://tests/support/core_fixture.gd")


func test_12_move_by_sum() -> void:
	var e := F.staged()
	var r := F.plan_cards(e, 0, ["speed_3", "speed_4"])
	assert_eq(e.state.player(0).position(), {"progress": 7, "spot": 0})
	var total := F.of_type(r.events, "speed_total")[0]
	assert_eq(total["speed"], 7)
	assert_eq(total["parts"].size(), 2)
	var mv := F.of_type(r.events, "move")[0]
	assert_eq(mv["path"], [1, 2, 3, 4, 5, 6, 7])
	assert_eq(mv["cause"], "reveal")


func test_13_land_on_free_spot() -> void:
	var e := F.staged([[0, 0], [7, 0]])
	F.plan_stay(e, [1])
	F.plan_cards(e, 0, ["speed_3", "speed_4"])
	F.run_until_turn(e, 0)
	assert_eq(e.state.player(0).position(), {"progress": 7, "spot": 1})


func test_14_blocked_lands_behind_passing_is_free() -> void:
	var e := F.staged([[0, 0], [7, 0], [7, 1], [3, 0], [3, 1]])
	F.plan_stay(e, [1, 2, 3, 4])
	F.plan_cards(e, 0, ["speed_3", "speed_4"])
	var evs := F.run_until_turn(e, 0)
	assert_eq(e.state.player(0).position(), {"progress": 6, "spot": 0})
	var blocked := F.of_type(evs, "blocked")
	assert_eq(blocked.size(), 1)
	assert_eq(blocked[0]["wanted"]["progress"], 7)
	assert_eq(blocked[0]["landed"], {"progress": 6, "spot": 0})


func test_15_blocked_repeatedly() -> void:
	var e := F.staged([[0, 0], [7, 0], [7, 1], [6, 0], [6, 1]])
	F.plan_stay(e, [1, 2, 3, 4])
	F.plan_cards(e, 0, ["speed_3", "speed_4"])
	F.run_until_turn(e, 0)
	assert_eq(e.state.player(0).position(), {"progress": 5, "spot": 0})


func test_16_stress_flips_until_speed() -> void:
	var e := F.staged()
	F.set_pile(e, 0, "deck", ["heat", "heat", "stress", "starter_speed_0", "speed_3", "speed_1"])
	F.set_pile(e, 0, "discard", [])
	var r := F.plan_cards(e, 0, ["stress", "speed_2"])
	var flip := F.of_type(r.events, "flip")[0]
	assert_eq(flip["cause"], "stress")
	assert_eq(flip["discarded"].map(func(c: Dictionary) -> String: return c["def"]),
		["heat", "heat", "stress", "starter_speed_0"])
	assert_eq(flip["result"]["def"], "speed_3")
	assert_eq(e.state.player(0).progress, 5, "3 + 2")
	assert_eq(e.state.player(0).discard.size(), 4)
	assert_eq(e.state.turn.symbols_used.size(), 1, "Stress counts as a used symbol")


func test_17_two_stress_both_before_adrenaline() -> void:
	var e := F.staged()
	F.set_pile(e, 0, "deck", ["speed_2", "heat", "speed_4", "speed_1"])
	var r := F.plan_cards(e, 0, ["stress", "stress"])
	var flips := F.of_type(r.events, "flip")
	assert_eq(flips.size(), 2)
	assert_eq(flips[0]["result"]["def"], "speed_2")
	assert_eq(flips[1]["result"]["def"], "speed_4")
	var last_flip := r.events.rfind(flips[1])
	var adrenaline_step := -1
	for i in r.events.size():
		if r.events[i]["type"] == "step" and r.events[i]["step"] == "ADRENALINE":
			adrenaline_step = i
			break
	assert_lt(last_flip, adrenaline_step)
	assert_eq(e.state.player(0).progress, 6)


func test_18_stress_reshuffles_discard_not_play_area() -> void:
	var e := F.staged()
	F.set_pile(e, 0, "deck", [])
	F.set_pile(e, 0, "discard", ["heat", "speed_2"])
	var r := F.plan_cards(e, 0, ["stress", "speed_1"])
	var flip := F.of_type(r.events, "flip")[0]
	assert_true(flip["reshuffled"])
	assert_eq(flip["result"]["def"], "speed_2")
	var ps := e.state.player(0)
	assert_eq(ps.progress, 3)
	for id in ps.play:
		assert_false(id in ps.deck or id in ps.discard, "play area stays out of the reshuffle")


func test_19_stress_without_any_speed_card() -> void:
	var e := F.staged()
	F.set_pile(e, 0, "deck", ["heat"])
	F.set_pile(e, 0, "discard", ["stress"])
	var r := F.plan_cards(e, 0, ["stress"])
	var flip := F.of_type(r.events, "flip")[0]
	assert_null(flip["result"])
	assert_eq(F.of_type(r.events, "speed_total")[0]["speed"], 0)
	assert_eq(e.state.player(0).progress, 0)
	assert_eq(e.state.turn.symbols_used.size(), 0, "unresolved Stress is not a used symbol")
