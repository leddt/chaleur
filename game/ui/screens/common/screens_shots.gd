extends Node
## Screenshot driver for the menu-side screens (debug tool, not player-facing).
##   xvfb-run -a -s "-screen 0 1600x900x24" tools/godot.sh --rendering-driver opengl3 \
##       res://ui/screens/common/screens_shots.tscn -- --shots=/abs/dir [--only=setup,garage]
## Opens every screen through the Router with mock data, saves PNGs, quits.
## Uses its own save file so the player's saved race is never touched.

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const SaveStore := preload("res://session/save_store.gd")
const MockMatch := preload("res://ui/screens/common/mock_match.gd")
const ShotsGarage := preload("res://ui/screens/common/screens_shots_garage.gd")

var dir := ""
var only: PackedStringArray = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			dir = arg.trim_prefix("--shots=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	if dir == "":
		push_error("screens_shots: pass -- --shots=DIR")
		get_tree().quit(1)
		return
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	tree.current_scene = null
	Session.save_store = SaveStore.new("user://shots/current.json")
	Session.save_store.delete()
	Session.launch_options = {}
	get_window().size = Vector2i(1280, 720)
	await _wait(0.3)
	if _want("main_menu"):
		await _open(&"main_menu", 3.5)
		await shot("01_main_menu")
	if _want("setup"):
		await _setup_shots()
	if _want("settings"):
		await _open(&"settings")
		await shot("05_settings")
	if _want("how_to_play"):
		for id: String in ["overview", "round", "step_SHIFT", "step_REVEAL", "step_REACT", "step_CORNER", "slipstream", "garage", "glossary"]:
			await _open(&"how_to_play", 0.6, {"page": id})
			await shot("06_howto_%s" % id)
	if _want("lobby"):
		await _open(&"lobby")
		await shot("07_lobby")
	if _want("garage"):
		await ShotsGarage.run(self)
	if _want("results"):
		Session.end_match()
		await _open(&"results", 3.2, {"mock": true})
		await shot("13_results")
	if _want("resume"):
		Session.end_match()
		MockMatch.ensure_draft(4242, true)  # saved to the driver's own store
		Session.end_match()
		await _open(&"main_menu", 2.0)
		await shot("14_main_menu_resume")
	if _want("wide"):
		get_window().size = Vector2i(1600, 900)
		await _wait(0.3)
		await _open(&"setup")
		await shot("15_wide_setup")
		await _open(&"results", 3.2, {"mock": true})
		await shot("16_wide_results")
	Session.abandon()
	print("screens_shots: done → ", dir)
	tree.quit()


func _setup_shots() -> void:
	Settings.last_seats = []
	await _open(&"setup")
	await shot("02_setup")
	var screen := get_tree().current_scene
	while screen.get(&"model").seats.size() < 6:
		screen.call(&"_on_add")
	screen.get(&"model").set_seat(2, "kind", "human")
	screen.get(&"model").set_seat(4, "handicap", 1)
	screen.get(&"model").garage_mode = "draft"
	screen.call(&"_rebuild_rows")
	screen.call(&"_refresh")
	await _wait(0.5)
	await shot("03_setup_6_seats")
	screen.get(&"model").set_seat(1, "name", "")
	screen.get(&"model").pool_regular = false
	screen.call(&"_rebuild_rows")
	screen.call(&"_refresh")
	await _wait(0.4)
	await shot("04_setup_error")
	Settings.last_seats = []


func _want(key: String) -> bool:
	return only.is_empty() or key in only


func _open(route: StringName, settle: float = 0.8, params: Dictionary = {}) -> void:
	if not await Router.go(route, params):
		push_error("screens_shots: cannot open " + route)
	await _wait(settle)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func shot(file_name: String) -> void:
	var path := dir.path_join(file_name + ".png")
	await Ui.screenshot(self, path)
	print("shot ", path)


func wait(seconds: float) -> void:
	await _wait(seconds)


func open(route: StringName, settle: float = 0.8, params: Dictionary = {}) -> void:
	await _open(route, settle, params)
