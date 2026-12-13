extends GutTest
## options(): shape and reason keys of disabled actions; preview_move.

const F := preload("res://tests/support/core_fixture.gd")
const G := preload("res://tests/support/garage_fixture.gd")


func test_plan_phase_options() -> void:
	var e := F.staged([[0, 0], [-1, 0]])
	F.set_heat(e, 0, 0)
	var o := e.options(0)
	assert_eq(o["phase"], RacePhase.PLAN)
	assert_true(o["waiting"])
	var a: Dictionary = o["actions"]
	assert_true(a["plan"]["ok"])
	assert_eq(a["unplan"]["reason"], "not_planned")
	assert_eq(a["boost"]["reason"], "wrong_phase")
	assert_eq(a["slipstream"]["reason"], "wrong_phase")
	var gears: Array = o["plan"]["gears"]
	assert_eq(gears.map(func(g: Dictionary) -> bool: return g["ok"]), [true, true, false, false])
	assert_eq(gears[2]["reason"], "need_heat")
	assert_eq(gears[3]["reason"], "gear_jump_too_big")
	assert_eq(gears[1]["cards_required"], 2)
	assert_eq((o["plan"]["playable"] as Array).size() + (o["plan"]["heat_cards"] as Array).size(), 7)
	F.plan_cards(e, 0, ["speed_1"])
	o = e.options(0)
	assert_false(o["waiting"])
	assert_eq(o["actions"]["plan"]["reason"], "already_planned")
	assert_true(o["actions"]["unplan"]["ok"])


func test_resolve_options() -> void:
	var e := F.staged([[0, 0], [-2, 0]])
	F.plan_cards(e, 0, ["speed_2"])
	F.plan_cards(e, 1, ["speed_1"])
	var o := e.options(0)
	assert_eq(o["step"], RaceStep.REACT)
	assert_true(o["waiting"])
	assert_eq(o["actions"]["slipstream"]["reason"], "wrong_step")
	assert_eq(o["actions"]["discard"]["reason"], "wrong_step")
	assert_eq(o["actions"]["adrenaline"]["reason"], "no_adrenaline")
	assert_true(o["actions"]["end_react"]["ok"])
	assert_eq(o["turn"]["speed"], 2)
	var other := e.options(1)
	assert_false(other["waiting"])
	assert_eq(other["actions"]["boost"]["reason"], "not_your_turn")
	assert_eq(other["actions"]["plan"]["reason"], "wrong_phase")


func test_cluttered_gear_option() -> void:
	var e := F.staged()
	F.set_pile(e, 0, "hand", ["speed_1", "heat", "heat", "heat", "heat", "heat", "heat"])
	var gears: Array = e.options(0)["plan"]["gears"]
	assert_false(gears[0]["cluttered"])
	assert_true(gears[1]["cluttered"])


func test_preview_in_plan() -> void:
	var e := F.staged([[2, 0]])
	F.set_heat(e, 0, 1)
	var pv := e.preview_move(0, 4)
	assert_eq(pv["to"], {"progress": 6, "spot": 0})
	assert_eq(pv["corners"], [{"corner_number": 1, "limit": 4, "speed": 4, "excess": 0}])
	assert_false(pv["spin_out"])
	pv = e.preview_move(0, 5)
	assert_eq(pv["heat"], 1)
	assert_false(pv["spin_out"])
	pv = e.preview_move(0, 7)
	assert_true(pv["spin_out"])
	assert_eq(pv["spin_corner"], 1)


func test_preview_in_turn_and_slipstream() -> void:
	var e := F.staged([[0, 0], [6, 0]])
	F.plan_stay(e, [1])
	F.plan_cards(e, 0, ["speed_4", "speed_1"])
	F.advance_to(e, 0, RaceStep.SLIPSTREAM)
	var pv := e.preview_move(0, 0, true)
	assert_eq(pv["to"]["progress"], 7)
	assert_eq(pv["speed"], 5, "slipstream does not add speed")
	assert_eq(pv["corners"][0]["excess"], 1)
	var boost := e.preview_move(0, 2)
	assert_eq(boost["speed"], 7)


func test_preview_before_the_reveal_move_counts_revealed_cards() -> void:
	# Regression: in REVEAL_CHOICE the car has not moved yet, the revealed
	# Speed 2 must be part of the forecast of choosing 1 on the brakes.
	var t := G.turn(["speed_2", "upg_10_brakes"], [], 6, 16)
	var e: RaceEngine = t["e"]
	assert_eq(e.state.sub_step, RaceStep.REVEAL_CHOICE)
	var pv := e.preview_move(0, 1)
	assert_eq(pv["to"]["progress"], 19)
	assert_eq(pv["speed"], 3)
	assert_eq(pv["corners"], [{"corner_number": 3, "limit": 3, "speed": 3, "excess": 0}])
