extends GutTest
## Hot-seat race screen, driven through the screen's own input path (review
## fixes): each planner sees their own counters, an Accelerate card is played
## from its checklist row (use_symbol), "X veut modifier son plan" shows X's
## handoff first, and re-asking (pause closed) keeps a discard selection.

const RaceScene := preload("res://ui/screens/race.tscn")
const F := preload("res://tests/unit/session/session_fixture.gd")
const ChecklistModel := preload("res://presentation/race/checklist_model.gd")

var _screen: Node
var _over := false
var _acc_card := ""
var _acc_pressed := false
var _acc_events: Array[Dictionary] = []
var _counter_checks := 0
var _seen: Array[String] = []


func before_each() -> void:
	_over = false
	_acc_card = ""
	_acc_pressed = false
	_acc_events.clear()
	_counter_checks = 0
	_seen.clear()
	Session.autosave = false


func after_each() -> void:
	if is_instance_valid(_screen):
		_screen.queue_free()
	_screen = null
	Session.end_match()
	Session.autosave = true


func _start(seed_value: int) -> void:
	var seats: Array[SeatInfo] = [SeatInfo.human("Inès", 0), SeatInfo.human("Max", 1), SeatInfo.bot("Zoé", 2)]
	assert_true(Session.start_local(F.config(1, seed_value, "quick"), "orsainville", seats))
	_screen = RaceScene.instantiate()
	add_child(_screen)
	_screen.director.pace = 0.0
	_screen.race_over_handler = func() -> void: _over = true
	Session.events_published.connect(_on_events)


func _on_events(events: Array[Dictionary]) -> void:
	for ev in events:
		if str(ev.get("type", "")) == "symbol_used" and str(ev.get("kind", "")) == "accelerate":
			_acc_events.append(ev)


func _wait(limit: float, done: Callable) -> void:
	var start := Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - start < limit * 1000.0:
		await wait_physics_frames(4)


func test_counters_accelerate_through_the_ui() -> void:
	_start(23)
	_screen.flow.input_opened.connect(_drive)
	await _wait(120.0, func() -> bool: return _over)
	Session.events_published.disconnect(_on_events)
	assert_true(_over, "hot-seat race over")
	assert_gte(_counter_checks, 2, "both planners checked")
	assert_true(_acc_pressed, "Accelerate row offered and pressed")
	assert_eq(_acc_events.size(), 1, "use_symbol accepted by the engine (once per icon)")
	if not _acc_events.is_empty():
		assert_eq(str(_acc_events[0]["card"]), _acc_card)
		assert_gte(int(_acc_events[0].get("bonus", 0)), 1, "the 4WD '+' counts")


func test_edit_request_shows_the_editors_handoff_first() -> void:
	_start(29)
	var inputs: Array = []
	_screen.flow.input_opened.connect(func(kind: String, p: int) -> void: inputs.append([kind, p]))
	await _wait(20.0, func() -> bool: return inputs.size() >= 1)
	assert_eq(inputs[0][0], "handoff")
	var first := int(inputs[0][1])
	_screen.flow.accept_handoff()
	await _wait(10.0, func() -> bool: return inputs.size() >= 2)
	_plan_like_bot(first)
	await _wait(10.0, func() -> bool: return inputs.size() >= 3)
	assert_eq(inputs[2][0], "handoff", "second planner's handoff")
	var second := int(inputs[2][1])
	assert_ne(second, first)
	# On the second planner's handoff, the first one asks to change their plan.
	var handoff: Node = _screen.flow.get(&"_handoff")
	handoff.emit_signal(&"edit_requested", first)
	await _wait(10.0, func() -> bool: return inputs.size() >= 4)
	assert_eq(inputs[3], ["handoff", first], "the editor gets their own handoff before their hand is shown")
	assert_true(_screen.hud.cockpit.is_covered(), "hand still hidden")
	assert_false(_screen.plan.is_open())


## Plays humans like the bot would; checks counters at each plan; plays the
## staged Accelerate card through its checklist row.
func _drive(kind: String, p: int) -> void:
	await wait_physics_frames(1)
	if not is_instance_valid(_screen):
		return
	match kind:
		"handoff":
			if p == 0 and _acc_card == "":
				_stage_accelerate()
			_screen.flow.accept_handoff()
		"cover":
			_screen.flow.reveal_hand()
		"plan":
			_check_counters(p)
			if p == 0 and _acc_card != "" and _screen.beats.vm.round_number == 1:
				_plan_accelerate()
			else:
				_plan_like_bot(p)
		"react":
			if p == 0 and not _acc_pressed and _press_accelerate():
				return
			assert_true(_screen.resolve.perform(Session._backend.bot_command(p, SeatInfo.BALANCED)))
		_:
			assert_true(_screen.resolve.perform(Session._backend.bot_command(p, SeatInfo.BALANCED)), kind)


func _check_counters(p: int) -> void:
	var pl: Dictionary = Session.public_snapshot()["players"][p]
	var cockpit = _screen.hud.cockpit
	assert_eq([cockpit.engine_badge.value, cockpit.deck_badge.value, cockpit.discard_badge.value],
		[int(pl["engine"]), int(pl["deck_count"]), int(pl["discard_count"])], "planner %d sees their own counters" % p)
	assert_eq(cockpit.shifter.current_gear, int(pl["gear"]))
	_counter_checks += 1


func _plan_like_bot(p: int) -> void:
	var cmd: Dictionary = Session._backend.bot_command(p, SeatInfo.BALANCED)
	_screen.plan.set_gear(int(cmd["gear"]))
	_screen.plan.select_cards(cmd["cards"])
	assert_true(_screen.plan.submit(), "plan %s" % cmd)


## Puts a 4WD (accelerate) upgrade in seat 0's hand before its first plan.
func _stage_accelerate() -> void:
	var e: RaceEngine = Session._backend.engine
	_acc_card = e.state.new_card("t0", "upg_47_4wd")
	e.state.player(0).hand.append(_acc_card)


func _plan_accelerate() -> void:
	var opts: Dictionary = Session.options(0)["plan"]
	var speed := ""
	for id: String in opts["playable"]:
		if id != _acc_card and Session.card_face(id).get("kind", "") in ["speed", "starter"]:
			speed = id
			break
	_screen.plan.set_gear(2)
	_screen.plan.select_cards([_acc_card, speed])
	assert_eq(_screen.plan.verdict(), "", "4WD + a Speed card in 2nd")
	assert_true(_screen.plan.submit())


## Presses the Accelerate checklist row exactly as a click would.
func _press_accelerate() -> bool:
	for row in _screen.hud.action.find_children("*", "ChecklistRow", true, false):
		var label: Label = row.get(&"_label")
		if label.text.begins_with(Txt.Race.ACTION_ACCELERATE) and row.state == &"available":
			_acc_pressed = true
			row.emit_signal(&"action_pressed")
			return true
	return false


func test_reasking_keeps_a_discard_selection() -> void:
	var seats: Array[SeatInfo] = [SeatInfo.human("Léa", 0), SeatInfo.bot("Max", 1), SeatInfo.bot("Zoé", 2)]
	assert_true(Session.start_local(F.config(1, 31), F.TRACK, seats))
	_screen = RaceScene.instantiate()
	add_child(_screen)
	_screen.director.pace = 0.0
	_screen.race_over_handler = func() -> void: _over = true
	var state := {"discard": false}
	_screen.flow.input_opened.connect(func(kind: String, p: int) -> void:
		await wait_physics_frames(1)
		if kind == "discard" and not state["discard"]:
			state["discard"] = true
			return
		if kind == "plan":
			_plan_like_bot(p)
		elif kind != "discard":
			_screen.resolve.perform(Session._backend.bot_command(p, SeatInfo.BALANCED)))
	await _wait(60.0, func() -> bool: return state["discard"] or _over)
	assert_true(state["discard"], "a discard step reached")
	var ids: Array = Session.options(0)["discardable"]
	_screen.hud.cockpit.hand.set_selected([ids[0]])
	var before: Array[String] = _screen.hud.cockpit.hand.selected_ids()
	_screen.flow.advance()  # what closing the pause menu does
	await wait_physics_frames(2)
	assert_eq(_screen.resolve.current_mode, "discard")
	assert_eq(_screen.hud.cockpit.hand.selected_ids(), before, "selection kept")
