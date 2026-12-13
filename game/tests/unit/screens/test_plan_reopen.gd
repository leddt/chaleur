extends GutTest
## Review (wave 2): closing the pause menu (race_menus.open_pause) and tapping
## the hand cover both call flow.advance(). While a local human is building a
## plan, advance() re-runs _ask_plan -> plan.open(), which resets the chosen
## gear and the selected cards: pausing mid-plan throws the plan away.

const RaceScene := preload("res://ui/screens/race.tscn")
const F := preload("res://tests/unit/session/session_fixture.gd")

var _screen: Node
var _store: RefCounted
var _plan_opened := false


func before_each() -> void:
	_store = Session.save_store
	Session.save_store = F.SaveStore.new("user://test_saves/review_plan.json")
	Session.autosave = false
	_plan_opened = false


func after_each() -> void:
	if is_instance_valid(_screen):
		_screen.queue_free()
	_screen = null
	Session.end_match()
	Session.save_store.delete()
	Session.save_store = _store
	Session.autosave = true


func test_pause_resume_keeps_the_plan_being_built() -> void:
	var seats: Array[SeatInfo] = [SeatInfo.human("Léa", 0), SeatInfo.bot("Max", 1), SeatInfo.bot("Zoé", 2)]
	assert_true(Session.start_local(F.config(1, 31), F.TRACK, seats))
	_screen = RaceScene.instantiate()
	add_child(_screen)
	_screen.director.pace = 0.0
	_screen.flow.input_opened.connect(func(kind: String, _p: int) -> void:
		if kind == "plan":
			_plan_opened = true)
	var start := Time.get_ticks_msec()
	while not _plan_opened and Time.get_ticks_msec() - start < 20000:
		await wait_process_frames(3)
	assert_true(_plan_opened, "plan panel opened for Léa")
	var cmd: Dictionary = Session._backend.bot_command(0, SeatInfo.BALANCED)
	_screen.plan.set_gear(int(cmd["gear"]))
	_screen.plan.select_cards(cmd["cards"])
	var before: Array[String] = _screen.hud.cockpit.hand.selected_ids()
	assert_eq(before.size(), int(cmd["gear"]) if not bool(_screen.plan.summary()["cluttered"]) else before.size())
	# What race_menus.open_pause does when "Reprendre" is chosen:
	_screen.flow.advance()
	await wait_process_frames(2)
	assert_eq(_screen.plan.gear, int(cmd["gear"]), "gear kept after pause")
	assert_eq(_screen.hud.cockpit.hand.selected_ids(), before, "selected cards kept after pause")
