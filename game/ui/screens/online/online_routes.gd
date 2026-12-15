extends RefCounted
## Screens of an online match. The garage and results screens have online
## variants (online_garage.gd, online_results.gd: waiting banners, rematch /
## back to the lobby); they are registered as extra Router routes.

const GARAGE := &"online_garage"
const RESULTS := &"online_results"


static func ensure() -> void:
	var router := _router()
	if router == null:
		return
	router.call(&"register_route", GARAGE, "res://ui/screens/online/online_garage.tscn")
	router.call(&"register_route", RESULTS, "res://ui/screens/online/online_results.tscn")


## Session.entry_route() with the online variants.
static func entry_route() -> StringName:
	ensure()
	var route: StringName = Session.entry_route()
	if not Session.is_online():
		return route
	match route:
		&"garage":
			return GARAGE
		&"results":
			return RESULTS
	return route


static func _router() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null(^"Router") if tree != null else null
