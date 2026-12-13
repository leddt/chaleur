extends GutTest
## rules-core §5 scenarios 6–11 (shift gears / play cards / cluttered hand).

const F := preload("res://tests/support/core_fixture.gd")


func _plan_ids(e: RaceEngine, p: int, gear: int, n: int) -> Dictionary:
	var ids := e.state.player(p).hand.slice(0, n)
	return {"type": "plan", "gear": gear, "cards": ids}


func test_06_shift_costs() -> void:
	var e := F.staged([[0, 0], [-1, 0]])
	F.set_pile(e, 0, "hand", ["speed_1", "speed_2", "speed_3", "speed_4", "speed_1", "speed_2", "speed_3"])
	assert_true(e.check(0, _plan_ids(e, 0, 2, 2)).ok, "1→2 free")
	var r := e.check(0, _plan_ids(e, 0, 4, 4))
	assert_false(r.ok)
	assert_eq(r.reason, &"gear_jump_too_big")
	F.set_pile(e, 0, "discard", [])
	assert_true(e.submit(0, _plan_ids(e, 0, 3, 3)).ok)
	var evs := F.plan_others(e)
	var shift := F.of_type(evs, "heat_paid").filter(func(ev: Dictionary) -> bool: return ev["p"] == 0)
	assert_eq(shift.size(), 1)
	assert_eq(shift[0]["cause"], "shift")
	assert_eq(e.state.player(0).engine.size(), 5)
	assert_eq(F.of_type(evs, "plans_revealed")[0]["gears"][0], {"from": 1, "to": 3, "heat_paid": 1})


func test_07_shift_two_needs_heat() -> void:
	var e := F.staged()
	e.state.player(0).gear = 2
	F.set_heat(e, 0, 0)
	var r := e.check(0, _plan_ids(e, 0, 4, 4))
	assert_eq(r.reason, &"need_heat")
	assert_eq(r.reason_args, {"amount": 1})
	e.state.player(0).gear = 4
	F.set_heat(e, 0, 1)
	F.set_pile(e, 0, "hand", ["speed_1", "speed_2", "speed_3", "speed_4", "speed_1", "speed_2", "speed_3"])
	assert_true(e.submit(0, _plan_ids(e, 0, 2, 2)).ok)
	assert_eq(e.state.player(0).engine.size(), 0)
	assert_eq(e.state.player(0).gear, 2)


func test_08_exact_card_count() -> void:
	var e := F.staged()
	e.state.player(0).gear = 3
	F.set_pile(e, 0, "hand", ["speed_1", "speed_2", "speed_3", "speed_4", "speed_1", "speed_2", "speed_3"])
	for n in [2, 4]:
		var r := e.check(0, _plan_ids(e, 0, 3, n))
		assert_eq(r.reason, &"wrong_card_count", "%d cards" % n)
		assert_eq(r.reason_args["need"], 3)
	assert_true(e.check(0, _plan_ids(e, 0, 3, 3)).ok)


func test_09_heat_not_playable_others_are() -> void:
	var e := F.staged()
	e.state.player(0).gear = 3
	F.set_pile(e, 0, "hand", ["heat", "stress", "starter_speed_0", "starter_speed_5", "speed_1", "speed_2", "starter_heat"])
	var hand := e.state.player(0).hand
	var r := e.check(0, {"type": "plan", "gear": 3, "cards": [hand[0], hand[1], hand[2]]})
	assert_eq(r.reason, &"heat_not_playable")
	r = e.check(0, {"type": "plan", "gear": 3, "cards": [hand[1], hand[2], hand[6]]})
	assert_eq(r.reason, &"heat_not_playable", "starter heat is a Heat card")
	assert_true(e.check(0, {"type": "plan", "gear": 3, "cards": [hand[1], hand[2], hand[3]]}).ok)


func test_10_cluttered_hand() -> void:
	var e := F.staged()
	var ps := e.state.player(0)
	ps.gear = 4
	F.set_pile(e, 0, "hand", ["speed_3", "speed_4", "heat", "heat", "heat", "heat", "heat"])
	F.set_pile(e, 0, "discard", [])
	var hand := ps.hand.duplicate()
	assert_eq(e.check(0, {"type": "plan", "gear": 4, "cards": hand.slice(0, 5)}).reason, &"wrong_card_count")
	var missing_speed := e.check(0, {"type": "plan", "gear": 4, "cards": [hand[0], hand[2], hand[3], hand[4]]})
	assert_eq(missing_speed.reason, &"cluttered_must_play_all")
	var opts := e.options(0)
	assert_true(opts["plan"]["gears"][3]["cluttered"])
	var r := e.submit(0, {"type": "plan", "gear": 4, "cards": hand.slice(0, 4)})
	assert_true(r.ok)
	var evs := r.events
	assert_eq(F.of_type(evs, "cluttered").size(), 1)
	assert_eq(F.of_type(evs, "move").size(), 0, "no move")
	assert_eq(ps.progress, 0)
	assert_eq(ps.gear, 1)
	assert_eq(F.of_type(evs, "gear_set")[0]["cause"], "cluttered")
	assert_eq(ps.discard.size(), 4, "all 4 played cards discarded")
	assert_eq(ps.hand.size(), 7, "hand redrawn to 7")
	assert_eq(F.steps(evs, 0), [
		["REVEAL", "active", ""], ["REVEAL", "done", ""],
		["ADRENALINE", "skipped", "cluttered"], ["REACT", "skipped", "cluttered"],
		["SLIPSTREAM", "skipped", "cluttered"], ["CORNER", "skipped", "cluttered"],
		["DISCARD", "skipped", "cluttered"],
		["REPLENISH", "active", ""], ["REPLENISH", "done", ""],
	])


func test_10b_cluttered_short_on_heat_does_not_softlock() -> void:
	var e := F.staged()
	var ps := e.state.player(0)
	ps.gear = 4
	F.set_pile(e, 0, "hand", ["speed_3", "heat"])
	assert_eq(e.options(0)["plan"]["gears"][3]["cards_required"], 2)
	assert_true(e.submit(0, {"type": "plan", "gear": 4, "cards": ps.hand.duplicate()}).ok)


func test_11_cluttered_last_car_gets_no_adrenaline() -> void:
	var e := F.staged([[5, 0], [2, 0]])
	assert_eq(e.state.adrenaline, [1])
	F.plan_cards(e, 0, ["speed_1"])
	var ps := e.state.player(1)
	ps.gear = 2
	F.set_pile(e, 1, "hand", ["speed_2", "heat", "heat"])
	var r := e.submit(1, {"type": "plan", "gear": 2, "cards": ps.hand.slice(0, 2)})
	var evs := r.events + F.finish_turn(e, 0)
	var steps1 := F.steps(evs, 1)
	assert_has(steps1, ["ADRENALINE", "skipped", "cluttered"])
	assert_has(steps1, ["REACT", "skipped", "cluttered"])
	assert_eq(F.of_type(evs, "adrenaline_used").size(), 0)
	assert_has(F.steps(evs, 0), ["ADRENALINE", "skipped", "not_last"])
	assert_eq(e.state.player(0).progress, 6, "first player moved normally")


func test_unplan_until_last_plan() -> void:
	var e := F.staged([[0, 0], [-1, 0]])
	assert_true(F.plan_cards(e, 0, ["speed_2"]).ok)
	assert_eq(e.pending_players(), [1])
	var r := e.submit(0, {"type": "unplan"})
	assert_true(r.ok)
	assert_eq(F.types(r.events), ["plan_withdrawn"])
	assert_eq(e.pending_players(), [0, 1])
	assert_eq(e.check(0, {"type": "unplan"}).reason, &"not_planned")
	F.plan_cards(e, 0, ["speed_2"])
	assert_eq(e.check(0, {"type": "plan", "gear": 1, "cards": []}).reason, &"already_planned")
	F.plan_cards(e, 1, ["speed_1"])
	assert_eq(e.state.phase, RacePhase.RESOLVE)
	assert_eq(e.check(0, {"type": "unplan"}).reason, &"wrong_phase")


func test_plan_bad_cards() -> void:
	var e := F.staged()
	var hand := e.state.player(0).hand
	assert_eq(e.check(0, {"type": "plan", "gear": 1, "cards": ["nope"]}).reason, &"card_not_in_hand")
	e.state.player(0).gear = 2
	assert_eq(e.check(0, {"type": "plan", "gear": 2, "cards": [hand[0], hand[0]]}).reason, &"duplicate_card")
	assert_eq(e.check(0, {"type": "plan", "gear": 7, "cards": []}).reason, &"invalid_gear")
	assert_eq(e.check(0, {"type": "plan"}).reason, &"bad_args")
	assert_eq(e.check(0, {"type": "fly"}).reason, &"unknown_command")
	assert_eq(e.check(5, {"type": "plan"}).reason, &"unknown_player")


func test_cluttered_without_heat_fillers() -> void:
	var e := F.staged()
	var ps := e.state.player(0)
	ps.gear = 2
	F.set_pile(e, 0, "hand", ["speed_4"])
	var r := e.submit(0, {"type": "plan", "gear": 2, "cards": ps.hand.duplicate()})
	assert_true(r.ok)
	assert_eq(F.of_type(r.events, "cluttered").size(), 1, "fewer playable cards than the gear")
	assert_eq(ps.progress, 0)
	assert_eq(ps.gear, 1)
