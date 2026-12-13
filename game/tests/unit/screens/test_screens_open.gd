extends GutTest
## Every non-race screen instantiates and builds without errors (mock data
## where needed); results renders from a finished headless bot race.

const SaveStore := preload("res://session/save_store.gd")
const MockMatch := preload("res://ui/screens/common/mock_match.gd")
const SCREENS: Array[String] = ["main_menu", "setup", "settings", "how_to_play", "lobby", "garage", "results"]

var _store: RefCounted
var _seats: Array[Dictionary]


func before_all() -> void:
	_store = Session.save_store
	_seats = Settings.last_seats
	Session.save_store = SaveStore.new("user://test_saves/screens.json")
	Session.save_store.delete()


func after_all() -> void:
	Session.abandon()
	Session.save_store = _store
	Settings.last_seats = _seats


func after_each() -> void:
	Session.end_match()


func _open(route: String) -> Control:
	var scene := load("res://ui/screens/%s.tscn" % route) as PackedScene
	assert_not_null(scene, route)
	var screen := scene.instantiate() as Control
	add_child_autofree(screen)
	await wait_physics_frames(3)
	return screen


func test_every_scene_builds() -> void:
	for route in SCREENS:
		if route == "garage":
			MockMatch.ensure_draft()
		var screen := await _open(route)
		assert_gt(screen.get_child_count(), 1, route)
		screen.queue_free()
		await wait_physics_frames(1)
		Session.end_match()


func test_results_from_a_finished_bot_race() -> void:
	assert_true(MockMatch.ensure_finished(4, 31, 1))
	assert_true(Session.is_finished())
	var screen := await _open("results")
	var ranking: Array[int] = screen.get(&"ranking")
	assert_eq(ranking, Session.ranking())
	assert_eq(ranking.size(), 4)
	var podium: Control = screen.get(&"podium")
	assert_eq((podium.get(&"entries") as Array).size(), 3)
	assert_eq(str((podium.get(&"entries") as Array)[0]["name"]), Session.seat(ranking[0]).name)
	var grid := _find_grid(screen.get(&"stats_table"))
	assert_not_null(grid)
	assert_eq(grid.columns, 5, "label column + 4 drivers")
	assert_eq(grid.get_child_count(), 5 * 9, "header + 8 stat rows")
	assert_false(Session.has_save(), "an all-bot race never writes the save")


func test_results_without_match_runs_a_mock_race() -> void:
	Session.end_match()
	var screen := await _open("results")
	assert_true(Session.is_finished())
	assert_gt((screen.get(&"ranking") as Array).size(), 0)


func test_how_to_play_pages_and_glossary() -> void:
	var screen := await _open("how_to_play")
	var pages: Array = screen.get(&"pages")
	assert_eq(pages.size(), Txt.help_pages().size() + 1)
	for i in pages.size():
		screen.call(&"show_page", i)
		assert_eq(screen.get(&"current"), i)
	screen.call(&"show_page", 99)
	assert_eq(screen.get(&"current"), pages.size() - 1, "clamped")
	assert_eq(screen.call(&"page_index", "garage"), pages.size() - 2)


func test_setup_reflects_model_and_blocks_invalid() -> void:
	Settings.last_seats = []
	var screen := await _open("setup")
	var model = screen.get(&"model")
	var start: KitButton = screen.get(&"start_button")
	assert_eq(start.disabled_reason(), "")
	model.set_seat(0, "name", "")
	screen.call(&"_refresh")
	assert_eq(start.disabled_reason(), Txt.UI.setup_error_name_empty(1))
	assert_true(start.disabled)


func _find_grid(node: Node) -> GridContainer:
	for c in node.get_children():
		if c is GridContainer:
			return c
		var g := _find_grid(c)
		if g != null:
			return g
	return null
