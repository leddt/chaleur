extends GutTest
## BotDriver decisions on staged situations (plan near a corner, cluttered
## hand, React, Slipstream, Discard, Garage draft / costs / speed choice).

const F := preload("res://tests/support/core_fixture.gd")
const G := preload("res://tests/support/garage_fixture.gd")

const LEVELS: Array[int] = [BotDriver.PRUDENT, BotDriver.BALANCED, BotDriver.AGGRESSIVE]


## Cars on a custom 1-lap track at `positions` (`[[progress, spot], …]`).
func _engine_on(track: RaceTrack, positions: Array) -> RaceEngine:
	var names: Array[String] = []
	for i in positions.size():
		names.append("P%d" % i)
	var e := RaceEngine.create(RaceConfig.make(names, 1, 1), track)
	for i in positions.size():
		F.place(e, i, int(positions[i][0]), int(positions[i][1]))
	F.restart_round(e)
	return e


func _speed_of(e: RaceEngine, cards: Array) -> int:
	var total := 0
	for id: Variant in cards:
		total += e.state.def_of(str(id)).fixed_speed()
	return total


func test_returns_nothing_when_not_waiting() -> void:
	var e := F.staged([[0, 0], [2, 0]])
	F.plan_cards(e, 0, ["speed_1"])
	assert_eq(BotDriver.decide(e, 0, BotDriver.BALANCED), {})


func test_decide_does_not_change_the_race() -> void:
	var e := F.staged([[0, 0], [2, 0]])
	var before := JSON.stringify(e.snapshot(RaceEngine.OMNISCIENT))
	BotDriver.decide(e, 0, BotDriver.AGGRESSIVE)
	assert_eq(JSON.stringify(e.snapshot(RaceEngine.OMNISCIENT)), before)


func test_plan_never_spins_with_an_empty_engine() -> void:
	for level in LEVELS:
		var e := F.staged([[2, 0]])
		F.set_heat(e, 0, 0)
		F.set_pile(e, 0, "hand", ["speed_4", "speed_4", "speed_3", "speed_1", "speed_2", "speed_3", "speed_4"])
		e.state.player(0).gear = 2
		var cmd := BotDriver.decide(e, 0, level)
		assert_true(e.check(0, cmd).ok, "legal plan, level %d" % level)
		var pv := e.preview_move(0, _speed_of(e, cmd["cards"]))
		assert_false(pv["spin_out"], "level %d plans %s" % [level, cmd])


func test_plan_goes_fast_on_a_straight() -> void:
	var e := _engine_on(RaceTrack.simple(60, [[50, 3]]), [[0, 0]])
	F.set_pile(e, 0, "hand", ["speed_4", "speed_4", "speed_3", "speed_1", "speed_2", "speed_3", "speed_4"])
	e.state.player(0).gear = 2
	var cmd := BotDriver.decide(e, 0, BotDriver.BALANCED)
	assert_eq(cmd["gear"], 4)
	assert_eq(_speed_of(e, cmd["cards"]), 15)


func test_cluttered_hand_plan_is_legal() -> void:
	var e := F.staged([[0, 0]])
	F.set_heat(e, 0, 0)
	F.set_pile(e, 0, "hand", ["speed_2", "heat", "heat", "heat", "heat", "heat", "heat"])
	e.state.player(0).gear = 3
	for level in LEVELS:
		var cmd := BotDriver.decide(e, 0, level)
		assert_true(e.check(0, cmd).ok, "level %d: %s" % [level, cmd])
		assert_eq((cmd["cards"] as Array).size(), 4, "level %d dumps as many Heat fillers as it can" % level)


func test_react_cools_down_first() -> void:
	var e := F.staged([[0, 0], [10, 1]])
	F.plan_stay(e, [1])
	F.set_pile(e, 0, "hand", ["speed_1", "heat", "heat"])
	F.plan(e, 0, 1, ["speed_1"])
	F.advance_to(e, 0, RaceStep.REACT)
	assert_eq(BotDriver.decide(e, 0, BotDriver.PRUDENT), {"type": "cooldown"})


func test_boost_on_a_straight() -> void:
	var e := _engine_on(RaceTrack.simple(40, [[30, 3]]), [[0, 0], [20, 1]])
	F.plan_stay(e, [1])
	F.plan_cards(e, 0, ["speed_1"])
	F.set_pile(e, 0, "deck", ["speed_3", "speed_2", "speed_4"])
	F.advance_to(e, 0, RaceStep.REACT)
	var cmd := BotDriver.decide(e, 0, BotDriver.AGGRESSIVE)
	while cmd["type"] == "adrenaline":
		e.submit(0, cmd)
		cmd = BotDriver.decide(e, 0, BotDriver.AGGRESSIVE)
	assert_eq(cmd, {"type": "boost"})


func test_no_boost_that_may_spin() -> void:
	for level in LEVELS:
		var e := _engine_on(RaceTrack.simple(40, [[3, 1]]), [[0, 0], [20, 1]])
		F.plan_stay(e, [1])
		F.plan_cards(e, 0, ["speed_1"])
		F.set_heat(e, 0, 1)
		F.advance_to(e, 0, RaceStep.REACT)
		var cmd := BotDriver.decide(e, 0, level)
		while cmd["type"] == "adrenaline":
			e.submit(0, cmd)
			cmd = BotDriver.decide(e, 0, level)
		assert_eq(cmd, {"type": "end_react"}, "level %d" % level)


func test_slipstream_taken_when_free() -> void:
	for level in LEVELS:
		var e := _engine_on(RaceTrack.simple(40, [[30, 3]]), [[0, 0], [2, 1]])
		F.plan_stay(e, [1])
		F.plan_cards(e, 0, ["speed_1"])
		F.advance_to(e, 0, RaceStep.SLIPSTREAM)
		assert_eq(BotDriver.decide(e, 0, level), {"type": "slipstream", "use": true, "boost": 0}, "level %d" % level)


func test_slipstream_refused_when_it_spins() -> void:
	for level in LEVELS:
		var e := _engine_on(RaceTrack.simple(40, [[2, 1]]), [[0, 0], [2, 1]])
		F.plan_stay(e, [1])
		F.plan_cards(e, 0, ["speed_2"])
		F.set_heat(e, 0, 0)
		F.advance_to(e, 0, RaceStep.SLIPSTREAM)
		assert_eq(BotDriver.decide(e, 0, level), {"type": "slipstream", "use": false}, "level %d" % level)


func test_discard_drops_low_cards_on_a_straight() -> void:
	var e := _engine_on(RaceTrack.simple(60, [[50, 3]]), [[0, 0]])
	F.plan_cards(e, 0, ["speed_2", "speed_2", "speed_2"])
	F.set_pile(e, 0, "hand", ["speed_1", "speed_4", "speed_3", "stress"])
	F.advance_to(e, 0, RaceStep.DISCARD)
	var cmd := BotDriver.decide(e, 0, BotDriver.BALANCED)
	assert_eq(F.def_ids(e, cmd["cards"]), ["speed_1"])


func test_draft_picks_the_most_valuable_upgrade() -> void:
	var e := RaceEngine.create(F.garage_config(2), F.track())
	var market: Array[String] = []
	for def_id in ["upg_17_heat", "upg_08_brakes", "upg_02_4wd"]:
		market.append(e.state.new_card("g", def_id))
	e.state.garage.market = market
	var picker := e.state.garage.picker()
	var cmd := BotDriver.decide(e, picker, BotDriver.BALANCED)
	assert_eq(e.state.def_id_of(cmd["card"]), "upg_02_4wd")


func test_garage_review_ready() -> void:
	var e := RaceEngine.create(F.garage_config(2), F.track())
	F.draft_all(e)
	assert_eq(BotDriver.decide(e, 0, BotDriver.PRUDENT), {"type": "garage_ready"})


func test_pays_an_upgrade_cost() -> void:
	var t := G.turn(["upg_07_brakes"], [], 1)
	var e: RaceEngine = t["e"]
	var cmd := BotDriver.decide(e, 0, BotDriver.BALANCED)
	assert_eq(cmd["type"], "pay_cost")
	assert_true(e.check(0, cmd).ok)


func test_speed_choice_avoids_a_spin() -> void:
	for level in LEVELS:
		var t := G.turn(["upg_10_brakes"], [], 1, 16)
		var cmd := BotDriver.decide(t["e"], 0, level)
		assert_eq(cmd["speed"], 1, "level %d: speed 5 would spin at the limit-3 corner" % level)


func test_speed_choice_spends_heat_for_distance() -> void:
	var t := G.turn(["upg_10_brakes"], [], 6, 16)
	assert_eq(BotDriver.decide(t["e"], 0, BotDriver.AGGRESSIVE)["speed"], 5)
