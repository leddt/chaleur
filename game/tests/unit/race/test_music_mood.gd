extends GutTest
## Race music context: calm while deciding, tense while a turn resolves on
## screen (held four bars inside a resolution, one bar before planning), final
## lap variants, podium, ignored beats.

const ViewModel := preload("res://presentation/race/race_view_model.gd")
const MusicMood := preload("res://presentation/race/music_mood.gd")


## Records what the mood sends (stands in for the Music autoload).
class FakeMusic:
	extends Node
	var calls: Array[String] = []

	func request(song: StringName, ctx: StringName) -> void:
		calls.append("%s/%s" % [song, ctx])

	func set_context(ctx: StringName) -> void:
		calls.append(String(ctx))

	func bar_seconds() -> float:
		return 2.0


var music: FakeMusic
var vm: RefCounted


func _mood(laps: int = 2) -> MusicMood:
	vm = ViewModel.new()
	var players: Array = []
	for i in 2:
		players.append({"gear": 1, "engine": 6, "lap": 1, "hand_count": 7, "deck_count": 11, "discard_count": 0,
			"progress": -1 - i, "spot": i % 2, "finished": false, "rank": 0, "planned": false})
	vm.load_snapshot({"players": players, "round": 1, "phase": "PLAN", "active": -1, "config": {"laps": laps}})
	music = autofree(FakeMusic.new())
	var mood: MusicMood = autofree(MusicMood.new())
	mood.setup(vm, music)
	return mood


func _beat(mood: MusicMood, ev: Dictionary, now: float, ignored: bool = false) -> void:
	vm.apply(ev)
	mood.on_beat(ev, ignored, now)


func test_starts_the_song_calm() -> void:
	var mood := _mood()
	mood.start(&"paddock_74", 0.0)
	assert_eq(music.calls, ["paddock_74/race_calm"])


func test_tense_while_resolving_then_calm_one_bar_after() -> void:
	var mood := _mood()
	mood.start(&"x", 0.0)
	mood.on_busy(true, 1.0)
	_beat(mood, {"type": "plan_submitted", "p": 1}, 1.0)
	assert_eq(mood.current, &"race_calm", "a plan arriving is still deciding")
	_beat(mood, {"type": "plans_revealed", "gears": {}, "order": [0, 1]}, 1.1)
	assert_eq(mood.current, &"race_tense")
	_beat(mood, {"type": "move", "p": 0, "to": {"progress": 5, "spot": 0}}, 1.5)
	mood.on_busy(false, 2.0)
	mood.refresh(3.5)
	assert_eq(mood.current, &"race_tense", "dwell: one bar after the last beat")
	mood.on_busy(true, 3.6)  # the next bot's turn: no flapping in between
	_beat(mood, {"type": "cooldown", "p": 1, "amount": 1}, 3.6)
	mood.on_busy(false, 3.8)
	mood.refresh(11.7)
	assert_eq(mood.current, &"race_tense", "mid-resolution: held four bars")
	mood.refresh(11.9)
	assert_eq(mood.current, &"race_calm", "a long human decision: calm")
	assert_eq(music.calls, ["x/race_calm", "race_tense", "race_calm"], "one switch each way")


func test_a_quick_react_choice_between_bot_turns_keeps_one_tense_run() -> void:
	var mood := _mood()
	mood.start(&"x", 0.0)
	mood.on_busy(true, 1.0)
	_beat(mood, {"type": "plans_revealed", "gears": {}, "order": [0, 1]}, 1.0)
	_beat(mood, {"type": "turn_started", "p": 1}, 1.2)
	_beat(mood, {"type": "move", "p": 1, "to": {"progress": 5, "spot": 0}}, 2.0)
	mood.on_busy(false, 3.0)  # the human's React choice: three seconds
	mood.refresh(5.5)
	mood.on_busy(true, 6.0)
	_beat(mood, {"type": "cooldown", "p": 0, "amount": 1}, 6.0)  # the click
	_beat(mood, {"type": "move", "p": 0, "to": {"progress": 7, "spot": 1}}, 6.3)
	mood.on_busy(false, 7.0)
	mood.refresh(8.0)
	_beat(mood, {"type": "turn_started", "p": 1}, 9.0)  # next bot turn
	mood.refresh(9.5)
	assert_eq(music.calls, ["x/race_calm", "race_tense"], "a single switch to tense, no pumping")


func test_a_new_round_ends_the_run_even_when_skipped() -> void:
	var mood := _mood()
	mood.start(&"x", 0.0)
	mood.on_busy(true, 1.0)
	_beat(mood, {"type": "plans_revealed", "gears": {}, "order": [0, 1]}, 1.0)
	assert_eq(mood.current, &"race_tense")
	_beat(mood, {"type": "round_started", "round": 2}, 2.0, true)
	mood.refresh(4.1)
	assert_eq(mood.current, &"race_calm", "planning: one bar of dwell, not four")


func test_beats_before_the_view_model_are_harmless() -> void:
	var mood: MusicMood = autofree(MusicMood.new())
	mood.on_beat({"type": "cooldown", "p": 0, "amount": 1}, false, 1.0)
	mood.on_beat({"type": "move", "p": 0}, false, 1.0)
	mood.on_busy(false, 2.0)
	assert_eq(mood.current, &"race_calm")


func test_short_react_beats_do_not_start_tension() -> void:
	var mood := _mood()
	mood.start(&"x", 0.0)
	vm.apply({"type": "plans_revealed", "gears": {}, "order": [0, 1]})
	mood.on_busy(true, 10.0)
	_beat(mood, {"type": "cooldown", "p": 0, "amount": 1}, 10.0)
	_beat(mood, {"type": "heat_paid", "p": 0, "amount": 1, "cause": "boost"}, 10.1)
	mood.on_busy(false, 10.2)
	assert_eq(mood.current, &"race_calm")


func test_instant_beats_never_pump_the_music() -> void:
	var mood := _mood()
	mood.start(&"x", 0.0)
	mood.on_busy(true, 1.0)
	_beat(mood, {"type": "plans_revealed", "gears": {}, "order": [0, 1]}, 1.0, true)
	_beat(mood, {"type": "move", "p": 0, "to": {"progress": 5, "spot": 0}}, 1.0, true)
	mood.on_busy(false, 1.0)
	assert_eq(mood.current, &"race_calm")
	assert_eq(music.calls, ["x/race_calm"])


func test_new_round_ends_the_tense_run() -> void:
	var mood := _mood()
	mood.start(&"x", 0.0)
	mood.on_busy(true, 1.0)
	_beat(mood, {"type": "move", "p": 0, "to": {"progress": 5, "spot": 0}}, 1.0)
	_beat(mood, {"type": "round_started", "round": 2}, 1.2)
	_beat(mood, {"type": "draw", "p": 0, "count": 1}, 1.3)
	mood.refresh(3.3)
	assert_eq(mood.current, &"race_calm", "planning follows: calm after the dwell, even mid-run")


func test_final_lap_soft_while_deciding_and_podium() -> void:
	var mood := _mood(2)
	mood.start(&"x", 0.0)
	mood.on_busy(true, 1.0)
	_beat(mood, {"type": "lap", "p": 0, "lap": 2}, 1.0)
	assert_eq(mood.current, &"final_lap")
	mood.on_busy(false, 1.5)
	mood.refresh(4.0)
	assert_eq(mood.current, &"final_lap_calm")
	_beat(mood, {"type": "race_finished", "ranking": [0, 1]}, 5.0, true)
	mood.refresh(5.0)
	assert_eq(mood.current, &"podium")


func test_single_lap_race_has_no_final_lap_mix() -> void:
	var mood := _mood(1)
	mood.start(&"x", 0.0)
	assert_eq(mood.current, &"race_calm")
