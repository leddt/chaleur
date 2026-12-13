extends "res://presentation/race/beats_cards.gd"
## Board beats: movement, blocks, laps, slipstream, corners and spin-outs
## (the car and the corner popups on the board). Base of race_beats.gd.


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
	_frame_corner(p, cid)
	await hud.board.corner_popup(cid, R.corner_popup(ev), kind)
	if paid > 0 or not ok:
		hud.standings.flash(p, Look.HEAT if ok else Look.DANGER)
	await wait(0.55 if paid > 0 or not ok else 0.3)
	await shot("corner" if ok else "corner_spin")


## Frames the car and the corner it just crossed, so the popup shows next to
## a visible corner (the follow camera may have left it at the screen edge).
func _frame_corner(p: int, cid: int) -> void:
	var model := hud.board.track() as TrackModel
	var at := int(vm.player(p).get("progress", 0))
	if model == null or model.space_count() <= 0:
		return
	hud.board.frame_span(p, at - posmod(at - cid, model.space_count()) - 1)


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
