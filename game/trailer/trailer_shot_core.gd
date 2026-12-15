extends Node
## Trailer capture, core of a shot (debug only; tools/trailer/README.md).
## Lifecycle: [method setup] (pre-roll, never in the footage) → wait until the
## screen is ready (scene change over, board masks baked and faded in, burning
## / chrome texts baked) → footage starts (frame 0) → [method timeline] runs
## while the footage rolls for [member duration] s → marks.json, quit.
## Time is counted in rendered frames (Movie Maker: fixed 60 fps), so every
## `at(t)` is frame-exact and reproducible whatever the machine speed.
## Lives under /root: it survives Router scene changes.

signal started

const FPS := 60
const PREROLL_TIMEOUT_MSEC := 20000

## Shot id (file name), set by trailer_main.gd.
var id := ""
## Directory for marks.json (capture.sh); "" = none.
var out_dir := ""
## Seconds of footage; <= 0: until timeline() returns.
var duration := 4.0
## Music tempo for at_beat() (the trailer cue; the editor cuts on beats).
var bpm := 120.0
## Settings.anim_speed for the shot (1.0 normal, 1.6 fast).
var anim_speed := 1.0
## Captured engine audio: SFX kept, music muted unless true.
var keep_music := false
## Extra quiet frames once ready, before frame 0 (lets layouts and tweens settle).
var settle_frames := 8
var _start := -1
var _origin := 0 ## Frame 0 of the clock: run() start (pre-roll), then the footage start.
var _timeline_done := false


# --- To override -------------------------------------------------------------

## Pre-roll: open screens, start races, place the camera. Not in the footage.
func setup() -> void:
	pass


## The footage, from t = 0. Use at() / wait() / beat helpers between actions.
func timeline() -> void:
	pass


## Extra readiness condition before frame 0 (default: always ready).
func is_ready_to_roll() -> bool:
	return true


# --- Time --------------------------------------------------------------------

## Seconds of footage so far (during setup(): seconds of pre-roll).
func now() -> float:
	return float(frame()) / FPS


## Frames of footage so far (during setup(): frames of pre-roll).
func frame() -> int:
	return Engine.get_frames_drawn() - _origin


## True once the footage rolls (after setup and the readiness wait).
func rolling() -> bool:
	return _start >= 0


## Waits until footage time [param t] (s, absolute from frame 0).
func at(t: float) -> void:
	var target := roundi(t * FPS)
	while frame() < target:
		await get_tree().process_frame


## Waits [param seconds] from now (frame-exact).
func wait(seconds: float) -> void:
	await at(now() + seconds)


## Waits until beat [param n] (0-based) of [member bpm], from frame 0.
func at_beat(n: float) -> void:
	await at(n * 60.0 / bpm)


func beat_seconds(n: float = 1.0) -> float:
	return n * 60.0 / bpm


## Waits until [param cond] returns true; false after [param timeout] s of footage/pre-roll frames.
func wait_until(cond: Callable, timeout: float = 15.0) -> bool:
	var waited := 0
	while not bool(cond.call()):
		if waited > roundi(timeout * FPS):
			push_warning("Trailer %s: wait_until timed out after %.1f s" % [id, timeout])
			return false
		waited += 1
		await get_tree().process_frame
	return true


func frames(n: int = 1) -> void:
	for i in n:
		await get_tree().process_frame


# --- Tree -------------------------------------------------------------------

## Current screen (scene) or null.
func screen() -> Node:
	return get_tree().current_scene


## First node under [param root] (current screen by default; /root if null) matching [param pred].
func find_first(pred: Callable, root: Node = null) -> Node:
	var stack: Array[Node] = [root if root != null else (screen() if screen() != null else get_tree().root)]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if bool(pred.call(n)):
			return n
		var kids := n.get_children()
		kids.reverse()
		stack.append_array(kids)
	return null


# --- Run (trailer_main.gd) ---------------------------------------------------

func run() -> void:
	_origin = Engine.get_frames_drawn()
	_prepare()
	await setup()
	var t0 := Time.get_ticks_msec()
	while _not_ready_reason() != "":
		if Time.get_ticks_msec() - t0 > PREROLL_TIMEOUT_MSEC:
			_fail("not ready after %d s: %s" % [PREROLL_TIMEOUT_MSEC / 1000, _not_ready_reason()])
			return
		await get_tree().process_frame
	await frames(settle_frames)
	_start = Engine.get_frames_drawn()
	_origin = _start
	print("Trailer %s: footage starts at frame %d (pre-roll %d ms)" % [id, _start, Time.get_ticks_msec() - t0])
	started.emit()
	_run_timeline()
	var total := roundi(duration * FPS)
	while (duration > 0.0 and frame() < total) or (duration <= 0.0 and not _timeline_done):
		await get_tree().process_frame
	_finish(frame() if duration <= 0.0 else total)


func _run_timeline() -> void:
	await timeline()
	_timeline_done = true


func _prepare() -> void:
	seed(id.hash())
	Settings.hints_muted = true
	Settings.anim_speed = anim_speed
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var away := InputEventMouseMotion.new()
	away.position = Vector2(-4000, -4000)
	get_viewport().push_input(away, true)
	var music_bus := AudioServer.get_bus_index(&"Music")
	if music_bus >= 0:
		AudioServer.set_bus_mute(music_bus, not keep_music)


## "" when the screen is ready for frame 0, else what is still pending.
func _not_ready_reason() -> String:
	if Router.is_busy():
		return "scene change"
	if not is_ready_to_roll():
		return "is_ready_to_roll() is false"
	var veil := get_tree().root.get_node_or_null(NodePath(SceneTransition.NODE_NAME))
	if veil != null and veil.get(&"_veil") is ColorRect and (veil.get(&"_veil") as ColorRect).modulate.a > 0.0:
		return "transition veil"
	var busy := find_first(func(n: Node) -> bool:
		if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
			return false
		if n is BoardView:
			return (n as BoardView).masks_pending() or not (n as BoardView)._layers.masks.is_settled()
		if n is KitFlameText or n is KitChromeText:
			return not bool(n.call(&"is_baked"))
		return false, get_tree().root)
	return "" if busy == null else "%s %s" % [busy.get_class(), busy.get_path()]


func _finish(frame_count: int) -> void:
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
		var f := FileAccess.open(out_dir.path_join("marks.json"), FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({"id": id, "fps": FPS, "start_frame": _start, "frames": frame_count}))
			f.close()
	print("Trailer %s: done, %d frames (%.2f s) from frame %d" % [id, frame_count, float(frame_count) / FPS, _start])
	# Freeing the screen here would crash coroutines still awaiting in the
	# timeline; quitting leaves them (benign "leaked at exit" warnings).
	await frames(2)
	_quit(0)


func _fail(msg: String) -> void:
	push_error("Trailer %s: %s" % [id, msg])
	printerr("Trailer %s: %s" % [id, msg])
	_quit(1)


func _quit(code: int) -> void:
	var music := get_tree().root.get_node_or_null(^"Music")
	if music != null and music.has_method(&"quit_game"):
		music.call(&"quit_game", code)
	else:
		get_tree().quit(code)
