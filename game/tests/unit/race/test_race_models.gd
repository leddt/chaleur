extends GutTest
## Step tracker model, view model, music mood.

const StepStates := preload("res://presentation/race/step_states.gd")
const ViewModel := preload("res://presentation/race/race_view_model.gd")
const MusicMood := preload("res://presentation/race/music_mood.gd")


func test_step_states() -> void:
	var s := StepStates.new()
	assert_eq(s.status_of(0), "active")
	assert_eq(s.active_key(), "SHIFT")
	s.reset_turn()
	assert_eq(s.status_of(1), "done")
	assert_eq(s.apply({"type": "step", "step": "REVEAL", "status": "active"}), 2)
	s.apply({"type": "step", "step": "REVEAL_COSTS", "status": "done"})
	assert_eq(s.status_of(2), "active", "sub-step done keeps the reveal going")
	s.apply({"type": "step", "step": "SLIPSTREAM", "status": "skipped", "reason": "no_car_ahead"})
	assert_eq(s.status_of(5), "skipped")
	assert_eq(s.states[5]["reason"], "Personne juste devant")
	assert_eq(s.apply({"type": "step", "step": "???"}), -1)


func _snap() -> Dictionary:
	var players: Array = []
	for i in 3:
		players.append({"gear": 1, "engine": 6, "lap": 1, "hand_count": 7, "deck_count": 11, "discard_count": 0,
			"progress": -1 - i, "spot": i % 2, "finished": false, "rank": 0, "planned": false})
	return {"players": players, "round": 1, "phase": "PLAN", "active": -1, "config": {"laps": 2}, "track": {"laps": 1}}


func test_view_model_follows_events() -> void:
	var vm := ViewModel.new()
	vm.load_snapshot(_snap())
	assert_eq(vm.laps, 2)
	assert_eq(vm.race_order(), [0, 1, 2] as Array[int])
	vm.apply({"type": "plan_submitted", "p": 1})
	assert_true(vm.player(1)["planned"])
	vm.apply({"type": "plans_revealed", "gears": {2: {"from": 1, "to": 3, "heat_paid": 1}}, "order": [0, 1, 2]})
	assert_eq(vm.player(2)["gear"], 3)
	assert_eq(vm.phase, "RESOLVE")
	vm.apply({"type": "heat_paid", "p": 2, "amount": 1, "cause": "shift"})
	assert_eq(vm.player(2)["engine"], 5)
	vm.apply({"type": "move", "p": 2, "to": {"progress": 9, "spot": 0}})
	assert_eq(vm.race_order()[0], 2, "leader by progress")
	vm.apply({"type": "cooldown", "p": 2, "amount": 1})
	assert_eq(vm.player(2)["engine"], 6)
	vm.apply({"type": "ranks", "ranks": [{"p": 1, "rank": 1}]})
	assert_eq(vm.race_order()[0], 1, "ranked finishers first")
	vm.apply({"type": "lap", "p": 2, "lap": 2})
	assert_eq(vm.leader_lap(), 2)


func test_music_mood() -> void:
	var vm := ViewModel.new()
	vm.load_snapshot(_snap())
	assert_eq(MusicMood.context(vm, [11, 32], 69), &"race_calm")
	vm.apply({"type": "plans_revealed", "gears": {}, "order": [0, 1, 2]})
	vm.apply({"type": "move", "p": 0, "to": {"progress": 30, "spot": 0}})
	vm.apply({"type": "move", "p": 1, "to": {"progress": 20, "spot": 0}})
	vm.apply({"type": "turn_started", "p": 1})
	assert_eq(MusicMood.context(vm, [11, 45], 69), &"race_calm")
	vm.apply({"type": "turn_started", "p": 0})
	assert_eq(MusicMood.context(vm, [11, 32], 69), &"race_tense", "2 spaces before corner 32")
	vm.apply({"type": "lap", "p": 0, "lap": 2})
	assert_eq(MusicMood.context(vm, [11, 32], 69), &"final_lap")
	vm.apply({"type": "race_finished", "ranking": [0, 1, 2]})
	assert_eq(MusicMood.context(vm, [11, 32], 69), &"podium")
	assert_true(MusicMood.near_corner(68, [1], 69), "wraps around the start line")
