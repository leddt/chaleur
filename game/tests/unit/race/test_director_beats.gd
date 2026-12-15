extends GutTest
## Director: every engine event type maps to a beat that runs without error,
## the queue drains in order, skip / hold work.

const Director := preload("res://presentation/race/director.gd")
const RaceBeats := preload("res://presentation/race/race_beats.gd")
const RaceHud := preload("res://presentation/race/race_hud.gd")

## core/README.md "Events" (exhaustive list).
const CORE_TYPES: Array[String] = [
	"race_started", "round_started", "plan_submitted", "plan_withdrawn", "plans_revealed", "turn_started",
	"step", "cards_revealed", "cluttered", "flip", "speed_total", "move", "blocked", "lap", "heat_paid",
	"cooldown", "adrenaline_used", "slipstream", "corner", "spin_out", "gear_set", "finish_crossed",
	"discard", "draw", "ranks", "race_finished", "draft_round", "draft_pick", "draft_discard", "draft_done",
	"garage_ready", "symbol_used", "cost_paid", "cost_fallback", "speed_chosen", "direct_play",
	"refresh_toggled", "accelerate_set", "refresh",
]


class Ctx:
	extends RefCounted
	var owner := 0
	var shots: Array[String] = []

	func cockpit_player() -> int:
		return owner

	func hand_visible() -> bool:
		return true

	func shot(key: String) -> void:
		shots.append(key)


var hud: RaceHud
var director: Director
var beats: RaceBeats
var ctx: Ctx


func before_each() -> void:
	hud = RaceHud.new()
	add_child_autofree(hud)
	hud.board.set_track(TrackLibrary.load("limoilou"))
	for i in 3:
		hud.board.add_car(i, Palette.player_color(i), i + 1)
	hud.board.place_cars({0: {"progress": 5, "spot": 0}, 1: {"progress": 4, "spot": 1}, 2: {"progress": 2, "spot": 0}})
	director = Director.new()
	director.pace = 0.0
	add_child_autofree(director)
	ctx = Ctx.new()
	beats = RaceBeats.new()
	var names: Array[String] = ["Léa", "Max", "Zoé"]
	var colors: Array[Color] = [Palette.player_color(0), Palette.player_color(1), Palette.player_color(2)]
	beats.setup(hud, director, ctx, names, colors)
	director.beats = beats
	hud.standings.setup(names, colors, [&"human", &"bot", &"bot"])
	var players: Array = []
	for i in 3:
		players.append({"gear": 2, "engine": 6, "lap": 1, "hand_count": 7, "deck_count": 10, "discard_count": 1,
			"progress": 5 - i, "spot": i % 2})
	beats.vm.load_snapshot({"players": players, "round": 1, "phase": "RESOLVE", "config": {"laps": 2}})


func _card(id: String, def: String, speed: int) -> Dictionary:
	return {"id": id, "def": def, "kind": "stress" if def == "stress" else ("heat" if def == "heat" else "speed"),
		"speed": speed, "speeds": [speed] if speed >= 0 else [], "symbols": [], "title": def}


## A plausible sample of each event type.
func _sample(type: String) -> Dictionary:
	var pos := {"progress": 6, "spot": 0}
	var c3 := _card("p0_c03", "speed_3", 3)
	var st := _card("p0_c21", "stress", -1)
	var samples := {
		"race_started": {"order": [0, 1, 2], "positions": [{"progress": -1, "spot": 0}, {"progress": -1, "spot": 1}, {"progress": -2, "spot": 0}]},
		"round_started": {"round": 2, "order": [0, 1, 2]},
		"plans_revealed": {"gears": {0: {"from": 1, "to": 3, "heat_paid": 1}, 1: {"from": 2, "to": 2, "heat_paid": 0}}, "order": [0, 1, 2], "adrenaline": [2]},
		"turn_started": {"index": 0, "count": 3},
		"step": {"step": "SLIPSTREAM", "status": "skipped", "reason": "no_car_ahead"},
		"cards_revealed": {"cards": [c3, st]},
		"flip": {"cause": "stress", "source": "p0_c21", "discarded": [_card("p0_c09", "heat", -1)], "result": _card("p0_c11", "speed_2", 2), "reshuffled": false},
		"speed_total": {"speed": 5, "parts": [{"source": "p0_c03", "value": 3}, {"source": "p0_c11", "value": 2}]},
		"move": {"from": {"progress": 5, "spot": 0}, "to": {"progress": 9, "spot": 0}, "path": [6, 7, 8, 9], "cause": "reveal"},
		"blocked": {"wanted": {"progress": 10, "spot": 0}, "landed": pos},
		"lap": {"lap": 2},
		"heat_paid": {"amount": 2, "cause": "corner"},
		"cooldown": {"amount": 1, "cards": [_card("p0_c05", "heat", -1)]},
		"slipstream": {"used": true, "distance": 2},
		"corner": {"corner_number": 2, "limit": 3, "speed": 6, "excess": 3, "heat_paid": 3, "ok": true},
		"spin_out": {"corner_number": 2, "back_to": {"progress": 31, "spot": 0}, "stress": 1, "cards": [st], "gear_before": 3},
		"gear_set": {"gear": 1, "cause": "spin_out"},
		"discard": {"cards": [c3], "cause": "discard"},
		"draw": {"count": 1, "cards": [c3], "reshuffled": true, "private_to": 0},
		"ranks": {"ranks": [{"p": 0, "rank": 1}]},
		"race_finished": {"ranking": [0, 1, 2]},
		"symbol_used": {"card": "g_c01", "symbol": 0, "kind": "plus", "amount": 1, "results": [c3]},
		"cost_paid": {"card": "g_c01", "symbol": 1, "amount": 1},
		"cost_fallback": {"card": "g_c01", "replacement": c3},
		"speed_chosen": {"card": "g_c02", "speed": 4},
		"direct_play": {"card": "g_c03"},
		"refresh_toggled": {"card": "g_c04", "symbol": 0, "on": false},
		"accelerate_set": {"card": "g_c05", "symbol": 0, "on": true},
		"refresh": {"cards": [c3]},
		"draft_round": {"round": 1, "market": [], "order": [0, 1, 2], "picker": 0},
		"draft_pick": {"round": 1, "card": c3, "next": 1},
		"draft_discard": {"round": 1, "cards": []},
		"draft_done": {"drafted": [], "quick_start": false},
	}
	var ev: Dictionary = samples.get(type, {}).duplicate(true)
	ev["type"] = type
	if type not in ["race_started", "round_started", "plans_revealed", "ranks", "race_finished", "draft_round", "draft_discard", "draft_done"]:
		ev["p"] = 0
	return ev


## Events with nothing to animate: the director routes them to beat_unknown.
const SILENT_TYPES: Array[String] = [
	"plan_withdrawn", "draft_round", "draft_pick", "draft_discard", "draft_done", "garage_ready", "accelerate_set",
]


func test_every_event_type_has_a_beat() -> void:
	var types: Array[String] = CORE_TYPES.duplicate()
	for t in Txt.event_types():
		if not (t in types):
			types.append(t)
	assert_true(beats.has_method(&"beat_unknown"))
	for t in types:
		if t in SILENT_TYPES:
			continue
		assert_true(beats.has_method(Director.method_for(t)), "beat for '%s'" % t)


func test_every_beat_runs_instantly_without_error() -> void:
	for t in CORE_TYPES:
		var ev := _sample(t)
		beats.vm.apply(ev)
		var m := Director.method_for(t)
		await beats.call(m if beats.has_method(m) else &"beat_unknown", ev)
	assert_eq(beats.steps.status_of(5), "skipped", "the SLIPSTREAM skipped step after the turn reset")
	pass_test("all beats ran")


func test_queue_drains_in_order_and_updates_tracker() -> void:
	var seen: Array[String] = []
	director.beat_started.connect(func(ev: Dictionary) -> void: seen.append(str(ev["type"])))
	var events: Array = [_sample("turn_started"), _sample("step"), _sample("move"), _sample("corner")]
	events[1] = {"type": "step", "p": 0, "step": "REVEAL", "status": "active"}
	director.enqueue(events)
	assert_true(director.is_busy())
	await wait_for_signal(director.drained, 5.0)
	assert_eq(seen, ["turn_started", "step", "move", "corner"])
	assert_false(director.is_busy())
	assert_eq(hud.top_bar.tracker.step_status(2), "active", "REVEAL active in the tracker")
	assert_eq(hud.top_bar.tracker.step_status(0), "done")


func test_animated_beats_and_skip() -> void:
	director.pace = 6.0
	var events: Array = [_sample("cards_revealed"), _sample("flip"), _sample("move"), _sample("heat_paid"), _sample("corner")]
	director.enqueue(events)
	await wait_physics_frames(3)
	assert_true(director.is_busy())
	director.skip()
	assert_true(director.instant(), "skipping makes the rest instant")
	await wait_for_signal(director.drained, 10.0)
	assert_true(director.is_skipping(), "skip is sticky across queues (bot commands)")
	director.enqueue([_sample("move")])
	assert_true(director.instant(), "the next queue plays instantly too")
	await wait_for_signal(director.drained, 5.0)
	director.stop_skipping()
	assert_false(director.is_skipping(), "a local human is asked: skip ends")
	assert_eq(hud.strip.player(), 0)


func test_skip_while_idle_is_sticky() -> void:
	director.pace = 6.0
	director.skip()
	assert_true(director.instant(), "pressed between two bot commands")
	director.stop_skipping()
	assert_false(director.instant())


func test_hold_pauses_between_beats() -> void:
	director.held = true
	director.enqueue([_sample("speed_total")])
	await wait_physics_frames(4)
	assert_true(director.is_busy(), "held: nothing played")
	director.held = false
	await wait_for_signal(director.drained, 3.0)
	assert_false(director.is_busy())


## Regression: a round where someone finished used to play the podium fanfare
## (music-like) over the race music at the end of every following round.
func test_round_ranks_play_no_fanfare() -> void:
	director.pace = 1.0
	var sfx := get_node_or_null(^"/root/Sfx")
	assert_not_null(sfx, "Sfx autoload")
	(sfx.get(&"_last_played_ms") as Dictionary).erase(&"podium")
	await beats.beat_ranks({"type": "ranks", "ranks": [{"p": 0, "rank": 1}]})
	assert_false((sfx.get(&"_last_played_ms") as Dictionary).has(&"podium"), "no podium fanfare mid-race")
