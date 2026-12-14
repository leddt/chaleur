extends Node
## `--scenario=<name>[,<name>…]` (session/scenarios/README.md): fast-forwards
## the engine to the scenario's moment, opens the real screen through the
## resume path (Session.open_save_data), plays the scenario's live command if
## any, then (with `--shots=DIR`) saves DIR/<name>.png once the screen has
## settled and quits (`--hold`: stay open). Lives under /root, so it survives
## the scene changes. Any failure prints a clear error and quits with code 1.

const Catalog := preload("res://session/scenarios/scenario_catalog.gd")
const Runner := preload("res://session/scenarios/scenario_runner.gd")
const Scenario := preload("res://session/scenarios/scenario.gd")
const ScreenMusic := preload("res://ui/screens/common/screen_music.gd")

## Seconds a scenario may take to reach its shot before it fails.
const TIMEOUT_MSEC := 30000

var shots_dir := ""
var hold := false
## Keep the first-time hints (off by default: they cover the moment shown).
var hints := false
var _director: Object
var _beat_at := -1
var _scenario: Scenario


## Prints every scenario (`--scenario-list`).
static func print_list() -> void:
	for s in Catalog.all():
		print("%-18s %s" % [s.name, s.doc])


func run(names: Array[String]) -> void:
	if names.is_empty():
		names = ["(none)"] as Array[String]   # → unknown scenario error, exit 1
	Settings.hints_muted = not hints
	if shots_dir != "":
		DirAccess.make_dir_recursive_absolute(shots_dir)
	for n in names:
		var err := await _run_one(n)
		if err != "":
			push_error("Scenario: " + err)
			printerr("Scenario: " + err)
			ScreenMusic.quit_game(1)
			return
	if shots_dir != "" and not hold:
		ScreenMusic.quit_game(0)



func _run_one(scenario_name: String) -> String:
	var t0 := Time.get_ticks_msec()
	_scenario = Catalog.find(scenario_name)
	if _scenario == null:
		return "unknown scenario '%s' (known: %s)" % [scenario_name, ", ".join(Catalog.names())]
	var r := Runner.run(_scenario)
	if not bool(r["ok"]):
		return str(r["error"])
	Session.end_match()
	if not Session.open_save_data(r["save"], false):
		return "scenario '%s': the match did not open (%s)" % [scenario_name, Session.last_error]
	Session.launch_options = {"shots_dir": "", "fast": false, "demo_humans": 0, "scenario": scenario_name}
	print("Scenario: %s reached after %d commands in %d ms, opening %s" % [scenario_name, r["commands"], r["msec"], Session.entry_route()])
	while Router.is_busy():
		await get_tree().process_frame
	if not await Router.go(Session.entry_route()):
		return "scenario '%s': screen %s did not open" % [scenario_name, Session.entry_route()]
	var err := await _wait_for_moment(r["live"], t0)
	if err != "" or shots_dir == "":
		return err
	var path := "%s/%s.png" % [shots_dir, scenario_name]
	await RenderingServer.frame_post_draw
	var saved := get_viewport().get_texture().get_image().save_png(path)
	if saved != OK:
		return "cannot write %s (%s)" % [path, error_string(saved)]
	print("Scenario: shot %s (%d ms since boot, %d ms for this scenario)" % [path, Time.get_ticks_msec(), Time.get_ticks_msec() - t0])
	return ""


## Waits until the screen shows the scenario's moment: the live command
## played (submitted here for a human, pumped by the screen for a bot) and its
## beat seen (`shot_beat` + `shot_delay`), or the screen idle for `settle` s.
func _wait_for_moment(live: Dictionary, t0: int) -> String:
	_director = null
	_beat_at = -1
	var live_pending := not live.is_empty()
	var stable_since := -1
	while true:
		await get_tree().process_frame
		var now := Time.get_ticks_msec()
		if now - t0 > TIMEOUT_MSEC:
			return "scenario '%s': screen not settled after %d s" % [_scenario.name, TIMEOUT_MSEC / 1000]
		_hook_director()
		if _beat_at >= 0:
			if now - _beat_at >= int(_scenario.shot_delay * 1000.0):
				return ""
			continue
		if not _settled():
			stable_since = -1
			continue
		if stable_since < 0:
			stable_since = now
		if live_pending:
			var p := int(live["p"])
			if Session.seats[p].is_human() and p in Session.waiting_for_local_humans() and now - stable_since >= 300:
				var res := Session.submit(p, live["cmd"])
				if not res.ok:
					return "scenario '%s': live command refused (%s)" % [_scenario.name, res.reason]
				live_pending = false
				stable_since = -1
			continue
		if _scenario.live and _scenario.shot_beat != "":
			continue  # the beat has not played yet
		if now - stable_since >= int(_scenario.settle * 1000.0):
			return ""
	return ""


## Idle: no scene change, no beat playing, no bot about to play.
func _settled() -> bool:
	if Router.is_busy() or get_tree().current_scene == null:
		return false
	if _director != null and bool(_director.call(&"is_busy")):
		return false
	return Session.is_finished() or not Session.bots_pending()


func _hook_director() -> void:
	var scene := get_tree().current_scene
	var d: Variant = scene.get(&"director") if scene != null else null
	if not d is Object or d == _director:
		return
	_director = d
	if _director.has_signal(&"beat_started"):
		_director.connect(&"beat_started", _on_beat)


func _on_beat(ev: Dictionary) -> void:
	if _beat_at >= 0 or _scenario == null or str(ev.get("type", "")) != _scenario.shot_beat:
		return
	if _scenario.shot_player >= 0 and int(ev.get("p", -1)) != _scenario.shot_player:
		return
	_beat_at = Time.get_ticks_msec()
