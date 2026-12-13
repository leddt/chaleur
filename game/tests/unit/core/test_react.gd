extends GutTest
## rules-core §5 scenarios 24–28 (Cooldown, Boost).

const F := preload("res://tests/support/core_fixture.gd")


## Car 0 leads (no Adrenaline) unless `last`; plans `gear` speed_1 cards and
## keeps 4 Heat in hand. Returns the engine at car 0's React step.
func _react_engine(gear: int, last: bool = false) -> RaceEngine:
	var e := F.staged([[0, 0], [10, 0]] if last else [[10, 0], [0, 0]])
	var defs := []
	for _i in gear:
		defs.append("speed_1")
	F.plan_stay(e, [1])
	F.plan_cards(e, 0, defs)
	F.set_pile(e, 0, "hand", ["heat", "heat", "heat", "heat"])
	F.run_until_turn(e, 0)
	return e


func _cooldowns(e: RaceEngine) -> int:
	var n := 0
	while e.submit(0, {"type": "cooldown"}).ok:
		n += 1
	return n


func test_24_cooldown_by_gear() -> void:
	var expected := {1: 3, 2: 1, 3: 0, 4: 0}
	for gear: int in expected:
		var e := _react_engine(gear)
		assert_eq(e.state.step, RaceStep.REACT)
		var heat_before := e.state.player(0).engine.size()
		assert_eq(_cooldowns(e), expected[gear], "gear %d" % gear)
		assert_eq(e.state.player(0).engine.size(), heat_before + int(expected[gear]))
	var adr := _react_engine(3, true)
	assert_eq(_cooldowns(adr), 1, "gear 3 + Adrenaline")


func test_24b_cooldown_reports_and_choice() -> void:
	var e := _react_engine(1)
	F.set_pile(e, 0, "hand", ["starter_heat", "heat"])
	var opt: Dictionary = e.options(0)["actions"]["cooldown"]
	assert_true(opt["ok"])
	assert_eq(opt["left"], 3)
	assert_eq(opt["cards"].size(), 2)
	var starter: String = e.state.player(0).hand[0]
	var r := e.submit(0, {"type": "cooldown"})
	assert_eq(r.events[0]["cards"][0]["def"], "heat", "plain Heat first by default")
	r = e.submit(0, {"type": "cooldown", "card": starter})
	assert_true(r.ok)
	assert_true(starter in e.state.player(0).engine)


func test_25_cooldown_without_heat_in_hand() -> void:
	var e := _react_engine(1)
	F.set_pile(e, 0, "hand", ["speed_1"])
	var r := e.check(0, {"type": "cooldown"})
	assert_eq(r.reason, &"no_heat_in_hand")
	assert_eq(e.options(0)["actions"]["cooldown"]["reason"], "no_heat_in_hand")
	var e3 := _react_engine(3)
	assert_eq(e3.check(0, {"type": "cooldown"}).reason, &"no_cooldown")


func test_26_boost_any_gear() -> void:
	for gear in [1, 2, 3, 4]:
		var e := _react_engine(gear)
		F.set_pile(e, 0, "deck", ["stress", "speed_2"])
		F.set_heat(e, 0, 3)
		var before := e.state.player(0).progress
		var r := e.submit(0, {"type": "boost"})
		assert_true(r.ok, "gear %d" % gear)
		assert_eq(e.state.player(0).engine.size(), 2, "1 Heat paid")
		var flip := F.of_type(r.events, "flip")[0]
		assert_eq(flip["cause"], "boost")
		assert_eq(flip["discarded"][0]["def"], "stress")
		assert_eq(e.state.player(0).progress, before + 2)
		assert_eq(e.state.turn.speed(), gear + 2)
		assert_eq(F.types(r.events).slice(0, 2), ["heat_paid", "flip"])


func test_27_boost_needs_heat_and_once() -> void:
	var e := _react_engine(1)
	F.set_heat(e, 0, 0)
	assert_eq(e.check(0, {"type": "boost"}).reason, &"need_heat")
	F.set_heat(e, 0, 2)
	assert_true(e.submit(0, {"type": "boost"}).ok)
	assert_eq(e.check(0, {"type": "boost"}).reason, &"boost_used")


func test_28_boost_without_speed_card() -> void:
	var e := _react_engine(1)
	F.set_pile(e, 0, "deck", ["heat", "stress"])
	F.set_pile(e, 0, "discard", ["starter_speed_5"])
	F.set_heat(e, 0, 2)
	assert_eq(e.check(0, {"type": "boost"}).reason, &"no_speed_card")
	assert_false(e.submit(0, {"type": "boost"}).ok)
	assert_eq(e.state.player(0).engine.size(), 2, "no Heat consumed")
