extends GutTest
## Router: unknown / missing routes, params, history (scene change injected).

const RouterScript := preload("res://ui/router.gd")
const SCENE := "res://ui/screens/boot.tscn"

var _router: RouterScript
var _opened: Array[PackedScene] = []


func before_each() -> void:
	_opened.clear()
	_router = RouterScript.new()
	_router.transition_seconds = 0.0
	_router.scene_changer = func(scene: PackedScene) -> Error:
		_opened.append(scene)
		return OK
	add_child_autofree(_router)


func test_known_routes_map_to_screen_files() -> void:
	assert_eq(_router.scene_path(&"race"), "res://ui/screens/race.tscn")
	assert_eq(_router.scene_path(&"how_to_play"), "res://ui/screens/how_to_play.tscn")
	assert_eq(_router.scene_path(&"nowhere"), "")
	assert_eq(RouterScript.ROUTES.size(), 10)


func test_unknown_route_stays_put() -> void:
	var ok: bool = await _router.go(&"nowhere", {"a": 1})
	assert_false(ok)
	assert_eq(_router.current_route, &"")
	assert_eq(_router.params(), {})
	assert_eq(_opened.size(), 0)
	assert_push_error("no screen for route")


func test_missing_scene_stays_put() -> void:
	_router.register_route(&"ghost", "res://ui/screens/does_not_exist.tscn")
	assert_false(_router.can_go(&"ghost"))
	var ok: bool = await _router.go(&"ghost")
	assert_false(ok)
	assert_push_error("no screen for route")


func test_params_and_history() -> void:
	_router.register_route(&"a", SCENE)
	_router.register_route(&"b", SCENE)
	_router.register_route(&"main_menu", SCENE)
	var changed: Array[StringName] = []
	_router.route_changed.connect(func(r: StringName) -> void: changed.append(r))
	assert_true(await _router.go(&"a", {"demo": true}))
	assert_eq(_router.current_route, &"a")
	assert_eq(_router.params(), {"demo": true})
	assert_true(await _router.go(&"b", {"x": 2}))
	assert_eq(_router.params()["x"], 2)
	assert_true(_router.can_go_back())
	var p := _router.params()
	p["x"] = 99
	assert_eq(_router.params()["x"], 2, "params() returns a copy")
	assert_true(await _router.back())
	assert_eq(_router.current_route, &"a")
	assert_eq(_router.params(), {"demo": true}, "back restores params")
	assert_false(_router.can_go_back())
	assert_true(await _router.go(&"b"))
	assert_true(await _router.go(&"main_menu"))
	assert_false(_router.can_go_back(), "main menu clears history")
	assert_eq(changed, [&"a", &"b", &"a", &"b", &"main_menu"] as Array[StringName])
	assert_eq(_opened.size(), 5)
	assert_false(_router.is_busy())
