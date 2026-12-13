extends GutTest
## rules-core §5 scenarios 46–49 (discard, replenish, deck exhaustion, reserve).

const F := preload("res://tests/support/core_fixture.gd")


func test_46_discard_rules() -> void:
	var e := F.staged()
	F.plan_cards(e, 0, ["speed_1"])
	var ids := F.set_pile(e, 0, "hand", ["speed_3", "stress", "heat", "starter_heat", "starter_speed_5"])
	F.advance_to(e, 0, RaceStep.DISCARD)
	assert_eq(e.options(0)["discardable"], [ids[0], ids[4]])
	for bad in [ids[1], ids[2], ids[3]]:
		assert_eq(e.check(0, {"type": "discard", "cards": [bad]}).reason, &"not_discardable")
	var r := e.submit(0, {"type": "discard", "cards": [ids[0]]})
	assert_true(r.ok)
	var ev := F.of_type(r.events, "discard")[0]
	assert_eq(ev["cards"][0]["id"], ids[0])
	assert_eq(ev["cause"], "discard")
	assert_false(ev.has("private_to"), "discarded cards are public")


func test_47_replenish_reshuffles_play_area() -> void:
	var e := F.staged()
	F.set_pile(e, 0, "deck", [])
	F.set_pile(e, 0, "discard", [])
	var played := F.plan_cards(e, 0, ["speed_1", "speed_2"])
	assert_true(played.ok)
	var play_ids := e.state.player(0).play.duplicate()
	var evs := F.finish_turn(e, 0)
	var draw := F.of_type(evs, "draw")[0]
	assert_true(draw["reshuffled"])
	assert_eq(draw["count"], 2)
	var hand := e.state.player(0).hand
	for id in play_ids:
		assert_true(id in hand)
	assert_eq(F.of_type(evs, "discard")[0]["cause"], "replenish")


func test_48_full_hand_after_spin_out_draws_nothing() -> void:
	var e := F.staged([[4, 0]])
	F.set_heat(e, 0, 0)
	F.set_pile(e, 0, "hand", ["speed_4", "speed_4", "speed_1", "speed_1", "speed_1", "speed_1", "speed_1", "speed_1"])
	e.state.player(0).gear = 2
	assert_true(F.plan(e, 0, 2, ["speed_4", "speed_4"]).ok)
	var evs := F.finish_turn(e, 0)
	assert_eq(F.of_type(evs, "spin_out").size(), 1)
	assert_eq(F.of_type(evs, "draw").size(), 0)
	assert_eq(e.state.player(0).hand.size(), 7)
	var e2 := F.staged([[4, 0]])
	F.set_heat(e2, 0, 0)
	F.set_pile(e2, 0, "hand", ["speed_4", "speed_4", "speed_1", "speed_1", "speed_1", "speed_1", "speed_1", "speed_1", "speed_1"])
	e2.state.player(0).gear = 2
	F.plan(e2, 0, 2, ["speed_4", "speed_4"])
	F.finish_turn(e2, 0)
	assert_eq(e2.state.player(0).hand.size(), 8, "no forced discard")


func test_49_empty_stress_reserve() -> void:
	var e := F.staged([[4, 0]])
	F.set_heat(e, 0, 0)
	e.state.stress_reserve.clear()
	F.plan_cards(e, 0, ["speed_4", "speed_4", "speed_4"])
	var evs := F.finish_turn(e, 0)
	var spin := F.of_type(evs, "spin_out")[0]
	assert_eq(spin["stress"], 0)
	assert_eq(spin["cards"], [])


func test_draw_fewer_when_everything_is_empty() -> void:
	var e := F.staged()
	F.set_pile(e, 0, "deck", [])
	F.set_pile(e, 0, "discard", [])
	F.plan_cards(e, 0, ["speed_1"])
	F.set_pile(e, 0, "play", [])
	var evs := F.finish_turn(e, 0)
	assert_eq(F.of_type(evs, "draw")[0]["count"], 0)
