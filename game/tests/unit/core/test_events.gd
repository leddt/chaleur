extends GutTest
## Event sequences: a full turn, step events with skip reasons, one step event
## per step for every turn of a full race.

const F := preload("res://tests/support/core_fixture.gd")
const Driver := preload("res://tests/support/scripted_driver.gd")


func test_full_turn_sequence() -> void:
	var e := F.staged()
	F.set_pile(e, 0, "deck", ["speed_2", "speed_4", "speed_1", "speed_1", "speed_1", "speed_1", "speed_1"])
	var evs := F.plan_cards(e, 0, ["speed_3"]).events
	F.set_pile(e, 0, "hand", ["speed_1"])
	assert_eq(F.types(evs), [
		"plan_submitted", "plans_revealed", "turn_started",
		"step", "cards_revealed", "speed_total", "move", "step",
		"step", "step",
		"step",
	])
	assert_eq(F.steps(evs, 0), [
		["REVEAL", "active", ""], ["REVEAL", "done", ""],
		["ADRENALINE", "active", ""], ["ADRENALINE", "done", ""],
		["REACT", "active", ""],
	])
	assert_eq(e.pending_players(), [0])
	var ts := F.of_type(evs, "turn_started")[0]
	assert_eq([ts["p"], ts["index"], ts["count"]], [0, 0, 1])
	evs = e.submit(0, {"type": "end_react"}).events
	evs += e.submit(0, {"type": "discard", "cards": []}).events
	assert_eq(F.types(evs), [
		"step", "step", "step", "step",
		"discard", "step", "step", "discard", "draw", "step",
		"round_started",
	])
	assert_eq(F.steps(evs, 0), [
		["REACT", "done", ""], ["SLIPSTREAM", "skipped", "no_car_ahead"],
		["CORNER", "skipped", "no_corner"], ["DISCARD", "active", ""],
		["DISCARD", "done", ""], ["REPLENISH", "active", ""], ["REPLENISH", "done", ""],
	])
	assert_eq(F.of_type(evs, "round_started")[0]["round"], 2)
	var draw := F.of_type(evs, "draw")[0]
	assert_eq(draw["private_to"], 0)
	assert_eq(draw["count"], 6)


func test_setup_events() -> void:
	var e := F.engine(3)
	var evs := e.setup_events()
	assert_eq(F.types(evs), ["race_started", "draw", "draw", "draw", "round_started"])
	var started := evs[0]
	assert_eq(started["order"], e.state.grid_order)
	assert_eq(started["positions"].size(), 3)
	assert_eq(F.of_type(evs, "round_started")[0]["order"], e.state.grid_order)


func test_skip_reasons() -> void:
	# nothing_to_do: leader in gear 3, no Heat, no Adrenaline.
	var e := F.staged([[10, 0], [0, 0]])
	F.set_heat(e, 0, 0)
	F.plan_stay(e, [1])
	var evs := F.plan_cards(e, 0, ["speed_1", "speed_1", "speed_1"]).events
	assert_has(F.steps(evs, 0), ["ADRENALINE", "skipped", "not_last"])
	assert_has(F.steps(evs, 0), ["REACT", "skipped", "nothing_to_do"])
	# nothing_to_discard: only Heat / Stress left in hand.
	e = F.staged()
	F.plan_cards(e, 0, ["speed_1"])
	F.set_pile(e, 0, "hand", ["heat", "stress"])
	evs = F.finish_turn(e, 0)
	assert_has(F.steps(evs, 0), ["DISCARD", "skipped", "nothing_to_discard"])
	# finished: no discard after crossing the line.
	e = F.staged([[22, 0]])
	evs = F.plan_cards(e, 0, ["speed_4"]).events + F.finish_turn(e, 0)
	assert_has(F.steps(evs, 0), ["DISCARD", "skipped", "finished"])
	assert_has(F.steps(evs, 0), ["SLIPSTREAM", "skipped", "finished"])


func test_every_turn_has_one_event_per_step() -> void:
	var res := Driver.run_race(F.engine(5, 2, 3))
	var evs: Array[Dictionary] = []
	evs.assign(res["events"])
	var turns := 0
	var current: Array = []
	for ev in evs:
		if ev["type"] == "turn_started":
			if turns > 0:
				_check_turn(current)
			turns += 1
			current = []
		elif ev["type"] == "step":
			current.append(ev)
	_check_turn(current)
	assert_gt(turns, 10)


func _check_turn(step_events: Array) -> void:
	var finals := step_events.filter(func(ev: Dictionary) -> bool: return ev["status"] != "active")
	assert_eq(finals.map(func(ev: Dictionary) -> String: return ev["step"]), Array(RaceStep.ORDER))
	for ev: Dictionary in finals:
		if ev["status"] == "skipped":
			assert_false(str(ev.get("reason", "")).is_empty(), "skipped step has a reason")
