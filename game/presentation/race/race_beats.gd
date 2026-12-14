extends "res://presentation/race/beats_board.gd"
## Race beats (DESIGN §5.3): one `beat_<type>(ev)` per engine event type
## (core/README.md "Events"). Turn flow, steps, gears and the finish here;
## movement, corners and spin-outs in beats_board.gd; cards in beats_cards.gd.

signal turn_began(p: int)
signal round_began(round_number: int)


func beat_race_started(ev: Dictionary) -> void:
	var positions := {}
	var list: Array = ev.get("positions", [])
	for i in list.size():
		positions[i] = list[i]
	hud.board.place_cars(positions)
	sfx(&"round_start")
	await banner(R.START_TITLE, R.START_SUB, Look.SUCCESS, 0.9)


func beat_round_started(ev: Dictionary) -> void:
	steps.reset_plan()
	hud.top_bar.tracker.set_plan_mode()
	hud.top_bar.tracker.set_round(int(ev.get("round", 1)), vm.leader_lap(), vm.laps)
	hud.strip.visible = false
	hud.board.clear_highlight()
	for p in vm.count():
		if not bool(vm.player(p).get("on_board", true)):
			hud.board.set_car_visible(p, false, not instant()) # Hall of Fame: off the board.
	round_began.emit(int(ev.get("round", 1)))
	sfx(&"round_start")
	await banner(R.round_title(int(ev.get("round", 1))), R.ROUND_SUB, Look.MUSTARD, 0.8)


func beat_plan_submitted(ev: Dictionary) -> void:
	if int(ev.get("p", -1)) in Session.local_humans():
		sfx(&"plan_locked")


func beat_plans_revealed(ev: Dictionary) -> void:
	steps.reset_turn()
	hud.top_bar.tracker.set_steps(steps.states)
	caption(ev)
	var gears: Dictionary = ev.get("gears", {})
	var double := false
	for k: Variant in gears.keys():
		var g: Dictionary = gears[k]
		var p := int(k)
		if int(g.get("to", 1)) != int(g.get("from", 1)):
			FloatText.spawn_beside(hud.fx_layer, R.gear_change(int(g.get("from", 1)), int(g.get("to", 1))), Look.TEXT,
				beside_row(p, -12.0))
		double = double or absi(int(g.get("to", 1)) - int(g.get("from", 1))) >= 2
		if is_cockpit(p):
			hud.cockpit.shifter.set_current(int(g.get("from", 1)))
			hud.cockpit.shifter.select(int(g.get("to", 1)), not instant())
	sfx(&"gear_double" if double else &"gear_shift")
	if ctx != null and ctx.has_method(&"on_plans_revealed"):
		await ctx.call(&"on_plans_revealed")
	await wait(0.7)


func beat_turn_started(ev: Dictionary) -> void:
	var p := int(ev.get("p", -1))
	steps.reset_turn()
	var tracker: StepTracker = hud.top_bar.tracker
	tracker.set_actor(name_of(p), color_of(p))
	tracker.set_steps(steps.states)
	tracker.set_round(vm.round_number, int(vm.player(p).get("lap", 1)), vm.laps)
	hud.strip.modulate.a = 1.0
	hud.strip.begin(p, name_of(p), color_of(p))
	hud.board.highlight_car(p)
	turn_began.emit(p)
	sfx(&"turn_start")
	hud.board.follow_car(p)
	await banner(R.turn_title(name_of(p)), R.turn_subtitle(int(ev.get("index", 0)), int(ev.get("count", 1))), color_of(p), 0.7)


func beat_step(ev: Dictionary) -> void:
	var i := steps.apply(ev)
	if i < 0:
		return
	var st: Dictionary = steps.states[i]
	hud.top_bar.tracker.set_step(i + 1, str(st["status"]), str(st["reason"]))
	if str(st["status"]) == "skipped" and not instant():
		_skip_caption(ev, str(ev.get("reason", "")))
		await wait(0.08)


## Why a step was skipped, as a muted caption (first-time hints on only).
func _skip_caption(ev: Dictionary, reason: String) -> void:
	if reason == "" or not hud.hints.enabled():
		return
	var step := str(ev.get("step", ""))
	caption(ev, R.skipped_caption(Txt.step_name(step), reason))


func beat_gear_set(ev: Dictionary) -> void:
	var p := int(ev.get("p", -1))
	if is_cockpit(p):
		hud.cockpit.shifter.select(int(ev.get("gear", 1)), not instant())
	sfx(&"gear_shift")
	caption(ev, R.gear_set_caption(name_of(p), int(ev.get("gear", 1))))
	await wait(0.35)


func beat_finish_crossed(ev: Dictionary) -> void:
	var p := int(ev.get("p", -1))
	sfx(&"finish")
	if instant():
		return
	hud.board.time_scale = director.call(&"board_scale")
	var party := Job.new().run(func() -> void: await hud.board.celebrate_finish(p))
	await banner(R.finish_title(name_of(p)), R.FINISH_SUB, color_of(p), 1.0, "finish")
	await party.wait()


## A round's finishers get their rank. No sound: each one already had the
## finish cue when crossing, and the podium fanfare belongs to the results
## screen only (it is music-like and must not play mid-race over the music).
func beat_ranks(ev: Dictionary) -> void:
	for r: Variant in ev.get("ranks", []):
		if r is Dictionary:
			caption({"type": "ranks", "p": int(r.get("p", -1))}, R.rank_caption(name_of(int(r.get("p", -1))), int(r.get("rank", 0))))
	await wait(0.3)


func beat_race_finished(ev: Dictionary) -> void:
	var ranking: Array = ev.get("ranking", [])
	var winner := int(ranking[0]) if not ranking.is_empty() else -1
	var music := hud.get_node_or_null(^"/root/Music") if hud.is_inside_tree() else null
	# The victory stinger plays once, on the results screen.
	if music != null and not instant():
		music.call(&"set_context", &"podium")
	if winner >= 0 and not instant():
		hud.board.follow_car(winner)
		hud.board.time_scale = director.call(&"board_scale")
		hud.board.celebrate_finish(winner)
	await banner(R.RACE_OVER, R.winner_sub(name_of(winner)), color_of(winner), 1.6, "podium")


## Events with nothing to animate (Garage draft events never reach the race
## screen in practice; `accelerate_set` is obsolete; `plan_withdrawn`):
## journal only.
func beat_unknown(_ev: Dictionary) -> void:
	pass
