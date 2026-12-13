extends "res://presentation/race/beats_cards.gd"
## Race beats (DESIGN §5.3): one `beat_<type>(ev)` per engine event type
## (core/README.md "Events"). Turn flow, steps, movement, corners, spin-outs,
## laps and the finish here; card beats in beats_cards.gd.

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


func beat_move(ev: Dictionary) -> void:
	var p := int(ev.get("p", -1))
	var to: Dictionary = ev.get("to", {})
	var cause := str(ev.get("cause", ""))
	if _skip_spin_move.get(p, false) or cause == "spin_out":
		_skip_spin_move.erase(p)
		hud.board.place_cars({p: to})
		return
	var path: Array[int] = []
	path.assign(ev.get("path", []))
	if path.is_empty():
		hud.board.place_cars({p: to})
		return
	if instant():
		hud.board.place_cars({p: to})
		return
	hud.board.time_scale = director.call(&"board_scale")
	var s := hud.get_node_or_null(^"/root/Sfx")
	if s != null:
		s.call(&"engine_rev", path.size())
	var effect := BoardView.MoveEffect.SLIPSTREAM if cause == "slipstream" else BoardView.MoveEffect.NORMAL
	if cause == "slipstream":
		sfx(&"slipstream")
		var job := Job.new().run(func() -> void: await hud.board.move_car(p, path, [int(to.get("spot", 0))], 1.4, effect))
		await wait(0.35)
		await shot("slipstream")
		await job.wait()
		return
	await hud.board.move_car(p, path, [int(to.get("spot", 0))], 1.0, effect)


func beat_blocked(ev: Dictionary) -> void:
	var p := int(ev.get("p", -1))
	sfx(&"blocked")
	caption(ev, R.blocked_caption(name_of(p)))
	if not instant():
		hud.board.time_scale = director.call(&"board_scale")
		await hud.board.bump_car(p)
	await shot("blocked")


func beat_lap(ev: Dictionary) -> void:
	var p := int(ev.get("p", -1))
	var lap := int(ev.get("lap", 1))
	hud.top_bar.tracker.set_round(vm.round_number, lap, vm.laps)
	if vm.laps > 1 and lap >= vm.laps and not final_lap_announced:
		final_lap_announced = true
		var music := hud.get_node_or_null(^"/root/Music") if hud.is_inside_tree() else null
		if music != null and not instant():
			music.call(&"play_stinger", &"final_lap")
			music.call(&"set_context", &"final_lap")
		await banner(R.LAST_LAP, R.final_lap_sub(name_of(p)), Look.MUSTARD, 1.1, "final_lap")
	elif lap > 1:
		sfx(&"lap")
		caption(ev, R.lap_caption(name_of(p), lap, vm.laps))
		await wait(0.3)


func beat_adrenaline_used(ev: Dictionary) -> void:
	sfx(&"adrenaline")
	caption(ev)
	await wait(0.3)


func beat_slipstream(ev: Dictionary) -> void:
	if bool(ev.get("used", false)):
		caption(ev)
		await wait(0.2)


func beat_corner(ev: Dictionary) -> void:
	var p := int(ev.get("p", -1))
	var ok := bool(ev.get("ok", true))
	var paid := int(ev.get("heat_paid", 0))
	var kind := BoardView.PopupKind.OK
	if not ok:
		kind = BoardView.PopupKind.DANGER
	elif paid > 0:
		kind = BoardView.PopupKind.WARN
	sfx(&"corner_ok" if ok and paid == 0 else &"corner_over")
	var cid := corner_id(int(ev.get("corner_number", 0)))
	if instant() or cid < 0:
		return
	hud.board.time_scale = director.call(&"board_scale")
	await hud.board.corner_popup(cid, R.corner_popup(ev), kind)
	if paid > 0 or not ok:
		hud.standings.flash(p, Look.HEAT if ok else Look.DANGER)
	await wait(0.55 if paid > 0 or not ok else 0.3)
	await shot("corner" if ok else "corner_spin")


func beat_spin_out(ev: Dictionary) -> void:
	var p := int(ev.get("p", -1))
	_skip_spin_move[p] = true
	var back: Dictionary = ev.get("back_to", {})
	if instant():
		hud.board.place_cars({p: back})
		return
	sfx(&"spin_out")
	ScreenFlash.flash(hud.fx_layer, Look.DANGER, 0.9)
	hud.board.time_scale = director.call(&"board_scale")
	var spin := Job.new().run(func() -> void: await hud.board.spin_out_car(p, back))
	await banner(R.SPIN_TITLE, R.spin_sub(name_of(p), int(ev.get("corner_number", 0)), int(ev.get("stress", 0))),
		Look.DANGER, 1.2, "spin_out")
	await spin.wait()
	var cards: Array = ev.get("cards", [])
	if hand_shown(p):
		for c: Variant in cards:
			await hud.cockpit.hand.fly_in(c, car_screen(p), true)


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


func beat_ranks(ev: Dictionary) -> void:
	for r: Variant in ev.get("ranks", []):
		if r is Dictionary:
			caption({"type": "ranks", "p": int(r.get("p", -1))}, R.rank_caption(name_of(int(r.get("p", -1))), int(r.get("rank", 0))))
	await wait(0.3)


func beat_race_finished(ev: Dictionary) -> void:
	var ranking: Array = ev.get("ranking", [])
	var winner := int(ranking[0]) if not ranking.is_empty() else -1
	var music := hud.get_node_or_null(^"/root/Music") if hud.is_inside_tree() else null
	if music != null and not instant():
		music.call(&"set_context", &"podium")
		music.call(&"play_stinger", &"victory")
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
