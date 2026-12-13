extends GutTest
## Headless smoke tests: race.tscn on a real Session match, instant pacing,
## all-bot race to the end; hot-seat race (2 humans + 1 bot) driven through
## the screen's own input path (handoff, plan panel, checklists).

const RaceScene := preload("res://ui/screens/race.tscn")
const F := preload("res://tests/unit/session/session_fixture.gd")

var _screen: Node
var _over := false
var _inputs: Dictionary = {}


func before_each() -> void:
	_over = false
	_inputs.clear()
	Session.autosave = false


func after_each() -> void:
	if is_instance_valid(_screen):
		_screen.queue_free()
	_screen = null
	Session.end_match()
	Session.autosave = true


func _open() -> Node:
	_screen = RaceScene.instantiate()
	add_child(_screen)
	_screen.director.pace = 0.0
	_screen.race_over_handler = func() -> void: _over = true
	return _screen


func _wait_over(seconds: float) -> void:
	var t := 0.0
	while not _over and t < seconds:
		await wait_physics_frames(10)
		t += 10.0 / 60.0
	await wait_physics_frames(2)


func test_all_bot_race_runs_to_the_end() -> void:
	assert_true(Session.start_local(F.config(1, 17), "limoilou", F.bots(3)))
	var screen := _open()
	await _wait_seconds_until_over(90.0)
	assert_true(_over, "race over reached")
	assert_true(Session.is_finished())
	assert_gt(screen.hud.journal.line_count(), 50, "journal filled as beats played")
	var order: Array[int] = screen.beats.vm.race_order()
	assert_eq(order, Session.ranking(), "standings end in podium order")
	assert_eq(screen.beats.vm.phase, RacePhase.FINISHED)


func test_hot_seat_race_through_the_ui() -> void:
	var seats: Array[SeatInfo] = [SeatInfo.human("Léa", 0), SeatInfo.human("Max", 1), SeatInfo.bot("Zoé", 2)]
	assert_true(Session.start_local(F.config(1, 23, "quick"), "orsainville", seats))
	var screen := _open()
	screen.flow.input_opened.connect(_on_input)
	await _wait_seconds_until_over(120.0)
	assert_true(_over, "hot-seat race over")
	assert_true(_inputs.has("handoff"), "handoff before each secret plan")
	assert_true(_inputs.has("plan"), "plan panel used")
	assert_true(_inputs.has("cover"), "hand covered during RESOLVE")
	assert_true(_inputs.has("react") or _inputs.has("discard"), "checklist used")


func _wait_seconds_until_over(limit: float) -> void:
	var start := Time.get_ticks_msec()
	while not _over and Time.get_ticks_msec() - start < limit * 1000.0:
		await wait_physics_frames(5)


## Plays the scripted humans through the screen API (what a click would do).
func _on_input(kind: String, p: int) -> void:
	_inputs[kind] = int(_inputs.get(kind, 0)) + 1
	await wait_physics_frames(1)
	if not is_instance_valid(_screen):
		return
	match kind:
		"handoff":
			_screen.flow.accept_handoff()
		"cover":
			_screen.flow.reveal_hand()
		"plan":
			var cmd: Dictionary = Session._backend.bot_command(p, SeatInfo.BALANCED)
			_screen.plan.set_gear(int(cmd["gear"]))
			_screen.plan.select_cards(cmd["cards"])
			var s: Dictionary = _screen.plan.summary()
			assert_eq(int(s["left"]), 0, "plan complete before Valider")
			assert_eq(_screen.plan.verdict(), "", "engine agrees with the plan")
			assert_true(_screen.plan.submit())
		_:
			var cmd: Dictionary = Session._backend.bot_command(p, SeatInfo.BALANCED)
			assert_true(_screen.resolve.perform(cmd), "%s: %s" % [kind, cmd])
