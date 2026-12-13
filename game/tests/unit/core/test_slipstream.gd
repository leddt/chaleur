extends GutTest
## rules-core §5 scenarios 29–35 (Slipstream) + DESIGN §2.4.

const F := preload("res://tests/support/core_fixture.gd")


## Car 0 starts at `start` and plays `defs`; the other cars stay put at `others`.
func _setup(start: int, defs: Array, others: Array, laps: int = 1) -> RaceEngine:
	var positions: Array = [[start, 0]]
	positions.append_array(others)
	var e := F.staged(positions, laps)
	var ids := []
	for i in range(1, positions.size()):
		ids.append(i)
	F.plan_stay(e, ids)
	F.plan_cards(e, 0, defs)
	return e


func _offered(e: RaceEngine) -> bool:
	F.advance_to(e, 0, RaceStep.SLIPSTREAM)
	return e.state.active() == 0 and e.state.step == RaceStep.SLIPSTREAM


func _skip_reason(evs: Array[Dictionary]) -> String:
	for s: Array in F.steps(evs, 0):
		if s[0] == "SLIPSTREAM":
			return s[2]
	return "?"


func test_29_same_space() -> void:
	var e := _setup(0, ["speed_4", "speed_1"], [[5, 0]])
	assert_true(_offered(e))
	var opt: Dictionary = e.options(0)["actions"]["slipstream"]
	assert_true(opt["ok"])
	assert_eq(opt["distance"], 2)
	var r := e.submit(0, {"type": "slipstream", "use": true})
	assert_eq(F.of_type(r.events, "slipstream")[0]["used"], true)
	assert_eq(F.of_type(r.events, "move")[0]["cause"], "slipstream")
	assert_eq(e.state.player(0).progress, 7)


func test_30_one_space_behind_only() -> void:
	assert_true(_offered(_setup(0, ["speed_4", "speed_1"], [[6, 0]])), "1 behind")
	var two_behind := _setup(0, ["speed_4", "speed_1"], [[7, 0]])
	var evs := F.advance_to(two_behind, 0, RaceStep.DISCARD)
	assert_eq(_skip_reason(evs), "no_car_ahead", "2 behind")
	var e := F.staged([[10, 0], [9, 0]])
	F.plan_stay(e, [0, 1])
	evs = F.run_until_turn(e, 1)
	assert_eq(_skip_reason(evs), "no_car_ahead", "car behind only")


func test_31_slipstream_blocked() -> void:
	var e := _setup(0, ["speed_4", "speed_1"], [[5, 0], [7, 0], [7, 1]])
	assert_true(_offered(e))
	var r := e.submit(0, {"type": "slipstream", "use": true})
	assert_eq(F.of_type(r.events, "blocked").size(), 1)
	assert_eq(e.state.player(0).position(), {"progress": 6, "spot": 0})


func test_32_slipstream_does_not_add_speed() -> void:
	var e := _setup(0, ["speed_4", "speed_1"], [[6, 0]])
	assert_true(_offered(e))
	var r := e.submit(0, {"type": "slipstream", "use": true})
	var evs := r.events + F.finish_turn(e, 0)
	var corner := F.of_type(evs, "corner")[0]
	assert_eq(corner["speed"], 5)
	assert_eq(corner["excess"], 1)
	assert_eq(corner["heat_paid"], 1)


func test_33_no_slipstream_across_finish() -> void:
	var e := _setup(18, ["speed_4"], [[23, 0]])
	assert_eq(_skip_reason(F.advance_to(e, 0, RaceStep.DISCARD)), "would_cross_finish")
	var two_laps := _setup(18, ["speed_4"], [[23, 0]], 2)
	assert_true(_offered(two_laps), "crossing the start line mid-race is fine")


func test_34_no_slipstream_after_finish() -> void:
	var e := _setup(20, ["speed_4", "speed_1"], [[25, 0]])
	assert_eq(_skip_reason(F.advance_to(e, 0, RaceStep.DISCARD)), "finished")


func test_35_hall_of_fame_car_is_gone() -> void:
	var e := F.staged([[0, 0], [5, 0]])
	var gone := e.state.player(1)
	gone.finished = true
	gone.rank = 1
	F.restart_round(e)
	F.plan_cards(e, 0, ["speed_4", "speed_1"])
	var evs := F.advance_to(e, 0, RaceStep.DISCARD)
	assert_eq(e.state.player(0).position(), {"progress": 5, "spot": 0}, "HoF car occupies no spot")
	assert_eq(_skip_reason(evs), "no_car_ahead")


func test_car_finished_this_round_still_counts_lap_agnostic() -> void:
	var e := F.staged([[46, 0], [25, 0]], 2)
	F.plan_cards(e, 0, ["speed_4"])
	F.plan_cards(e, 1, ["speed_1"])
	var evs := F.run_until_turn(e, 1)
	assert_true(e.state.player(0).finished)
	assert_eq(e.state.player(0).progress, 50)
	F.advance_to(e, 1, RaceStep.SLIPSTREAM)
	assert_eq(e.state.step, RaceStep.SLIPSTREAM, "space 2 on another lap still counts")
	assert_true(evs.size() > 0)
