extends Node
## Debug/QA hooks of the race screen (DESIGN §9). Router params:
## `demo` (all-bot race through the real UI), `shots_dir` (numbered PNGs at
## key beats, quit at the end), `fast` (quicker pacing; instant without shots),
## `demo_humans` (N first seats become "scripted humans": BotDriver decisions
## played through the human UI path — plan screen, handoff, checklists).
## `--demo-humans=N` on the command line works too until boot forwards it.

const R := preload("res://ui/text/txt_race.gd")
const SHOT_SIZE := Vector2i(1280, 720)
const ACT_DELAY := 0.55

var screen: Node ## race.gd
var enabled := false
var shots_dir := ""
var pace := 1.0
var scripted: Array[int] = []
var _taken: Dictionary = {}
var _index := 0


func prepare(params: Dictionary) -> void:
	enabled = bool(params.get("demo", false))
	shots_dir = str(params.get("shots_dir", ""))
	if not enabled:
		return
	if bool(params.get("fast", false)):
		pace = 1.6 if shots_dir != "" else 0.0
	var n := int(params.get("demo_humans", _cmdline_int("--demo-humans", 0)))
	if n > 0:
		_make_humans(n)
	if shots_dir != "":
		DirAccess.make_dir_recursive_absolute(shots_dir)
		get_window().size = SHOT_SIZE
	print("Race demo: humans=%s pace=%.1f shots=%s" % [scripted, pace, shots_dir])


func start() -> void:
	if not enabled:
		return
	screen.flow.input_opened.connect(_on_input)
	screen.director.beat_started.connect(_on_beat)


## Saves a numbered screenshot once per [param key] (shots mode only).
func shot(key: String) -> void:
	if shots_dir == "" or _taken.has(key) or not is_inside_tree():
		return
	_taken[key] = true
	await RenderingServer.frame_post_draw
	_index += 1
	var img := get_viewport().get_texture().get_image()
	var path := "%s/%02d_%s.png" % [shots_dir, _index, key]
	img.save_png(path)
	print("Race demo: shot ", path)


## Race over. True when the demo quits instead of opening the results.
func finish() -> bool:
	if not enabled or shots_dir == "":
		return false
	await shot("end")
	get_tree().quit()
	return true


func _on_input(kind: String, p: int) -> void:
	if not (p in scripted):
		return
	await _pause(ACT_DELAY)
	match kind:
		"handoff":
			await shot("handoff")
			screen.flow.accept_handoff()
		"cover":
			await shot("hand_cover")
			screen.flow.reveal_hand()
		"plan":
			var cmd := _decide(p)
			if cmd.get("type", "") != "plan":
				return
			screen.plan.set_gear(int(cmd["gear"]))
			await _pause(0.35)
			screen.plan.select_cards(cmd["cards"])
			await _pause(0.5)
			await shot("plan")
			if not screen.plan.submit():
				Session.submit(p, cmd)
		_:
			var cmd := _decide(p)
			if cmd.is_empty():
				return
			if kind == "discard" and cmd.get("type", "") == "discard":
				screen.hud.cockpit.hand.set_selected(cmd.get("cards", []))
				await _pause(0.4)
			var rows: int = screen.hud.action.body_count()
			if kind != "react" or rows >= 3:
				await shot(kind)
			screen.resolve.perform(cmd)


func _on_beat(ev: Dictionary) -> void:
	var type := str(ev.get("type", ""))
	if shots_dir == "":
		return
	if type == "round_started" and int(ev.get("round", 1)) == 3:
		await _pause(1.6)
		screen.hud.journal.set_open(true)
		await _pause(0.5)
		await shot("journal")
		screen.hud.journal.set_open(false)
	elif type == "move" and str(ev.get("cause", "")) == "reveal" and not (int(ev.get("p", -1)) in scripted) \
			and screen.beats.vm.round_number >= 2:
		await _pause(0.35)
		await shot("watch")


func _decide(p: int) -> Dictionary:
	var backend: Variant = Session.get("_backend")
	if backend == null:
		return {}
	return backend.call(&"bot_command", p, SeatInfo.BALANCED)


func _pause(seconds: float) -> void:
	var t := seconds / maxf(pace, 1.0) if pace > 0.0 else 0.05
	await get_tree().create_timer(t).timeout


func _make_humans(n: int) -> void:
	var seats: Array[SeatInfo] = []
	for i in Session.seats.size():
		var s: SeatInfo = Session.seats[i]
		seats.append(SeatInfo.human(s.name, s.color_index) if i < n else s.duplicate_seat())
		if i < n:
			scripted.append(i)
	var cfg := RaceConfig.from_dict(Session.config().to_dict())
	if bool(cfg.garage.get("enabled", false)):
		cfg.garage["quick_start"] = true
	var track := Session.track_id
	Session.autosave = false
	if not Session.start_local(cfg, track, seats):
		push_error("Race demo: cannot restart with humans (%s)" % Session.last_error)
		scripted.clear()


static func _cmdline_int(flag: String, fallback: int) -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(flag + "="):
			return arg.get_slice("=", 1).to_int()
	return fallback
