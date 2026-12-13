extends Node
## Screen navigation (autoload `Router`, DESIGN §7). A route is a screen scene
## `res://ui/screens/<route>.tscn`. Screens read their parameters with
## `Router.params()` in `_ready`.
##
## [codeblock]
## Router.go(&"race", {"demo": true})   # fade out, change scene, fade in
## Router.back()                        # previous route with its params
## [/codeblock]

## Emitted once the new screen is in the tree (before the fade-in ends).
signal route_changed(route: StringName)

const ROUTES: Array[StringName] = [
	&"main_menu", &"setup", &"lobby", &"garage", &"race", &"results", &"settings", &"how_to_play",
	&"tracks", &"track_editor",
]
const SCREEN_DIR := "res://ui/screens"
const HISTORY_MAX := 16

## Fade duration of each half of the transition (0 = instant).
var transition_seconds := SceneTransition.DEFAULT_SECONDS
## Replaces `SceneTree.change_scene_to_packed` (tests). Signature: (PackedScene) -> Error.
var scene_changer: Callable

var current_route: StringName = &""
var _params: Dictionary = {}
var _history: Array[Dictionary] = []
var _extra_routes: Dictionary = {}
var _busy := false


## Parameters of the current route (a copy).
func params() -> Dictionary:
	return _params.duplicate()


## Opens [param route]. Returns false (and stays) if the route is unknown,
## its scene is missing, or a change is already running. Going to
## `main_menu` clears the history.
func go(route: StringName, route_params: Dictionary = {}) -> bool:
	return await _change(route, route_params, true)


## Back to the previous route (with its params, overridden by
## [param params_patch]: e.g. the track editor makes « Circuits » select the
## track just edited); false when there is none.
func back(params_patch: Dictionary = {}) -> bool:
	if _history.is_empty():
		return false
	var prev: Dictionary = _history.pop_back()
	var prev_params: Dictionary = (prev["params"] as Dictionary).duplicate()
	prev_params.merge(params_patch, true)
	return await _change(prev["route"], prev_params, false)


func can_go(route: StringName) -> bool:
	return ResourceLoader.exists(scene_path(route))


func can_go_back() -> bool:
	return not _history.is_empty()


func is_busy() -> bool:
	return _busy


## Scene path of a route ("" if not a route).
func scene_path(route: StringName) -> String:
	if _extra_routes.has(route):
		return _extra_routes[route]
	if route in ROUTES:
		return "%s/%s.tscn" % [SCREEN_DIR, route]
	return ""


## Adds or overrides a route (online screen variants, debug and tests).
func register_route(route: StringName, path: String) -> void:
	_extra_routes[route] = path


func _change(route: StringName, route_params: Dictionary, remember: bool) -> bool:
	var path := scene_path(route)
	if path == "" or not ResourceLoader.exists(path):
		push_error("Router: no screen for route '%s'" % route)
		return false
	if _busy:
		push_error("Router: '%s' requested during another change" % route)
		return false
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("Router: '%s' is not a scene" % path)
		return false
	_busy = true
	var tree := get_tree()
	await SceneTransition.cover(tree, transition_seconds)
	KitToast.clear_all(tree.root)
	var err: Error = scene_changer.call(scene) if scene_changer.is_valid() else tree.change_scene_to_packed(scene)
	if err != OK:
		push_error("Router: cannot open '%s' (%s)" % [path, error_string(err)])
		await SceneTransition.reveal(tree, transition_seconds)
		_busy = false
		return false
	if remember and current_route != &"" and current_route != route:
		_history.append({"route": current_route, "params": _params})
		if _history.size() > HISTORY_MAX:
			_history.pop_front()
	if route == &"main_menu":
		_history.clear()
	current_route = route
	_params = route_params.duplicate(true)
	if scene_changer.is_valid():
		route_changed.emit(route)
	else:
		await tree.process_frame  # change_scene is deferred: the new screen is now ready
		route_changed.emit(route)
	await SceneTransition.reveal(tree, transition_seconds)
	_busy = false
	return true
