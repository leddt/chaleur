extends GutTest
## Review fixes of the online screens (wave 3): the host leaving after the
## race is only a toast, a lost client is offered to rejoin, the drop bar
## hands a waited-for car to a computer, the host lobby title stays short
## ("Salon complet" when full), the host's "Retour au salon" asks first and
## clients are told why they are back in the lobby.

const OnlineWatch := preload("res://ui/screens/online/online_watch.gd")
const DropBar := preload("res://ui/screens/online/drop_bar.gd")
const Room := preload("res://ui/screens/online/lobby_room.gd")
const RaceScene := preload("res://ui/screens/race.tscn")
const LobbyScene := preload("res://ui/screens/lobby.tscn")
const PauseMenu := preload("res://presentation/race/pause_menu.gd")
const Puppet := preload("res://ui/screens/online/online_puppet.gd")

var _host: Control
var _routes: Array[StringName] = []
var _nodes: Array[Node] = []
var _puppet: Puppet
var _changer: Callable
var _fade := 0.0


func before_each() -> void:
	_routes.clear()
	_host = Control.new()
	add_child(_host)
	Net.lookup_hints = false
	Net.player_name = "Léa"
	Session.autosave = false
	_changer = Router.scene_changer
	_fade = Router.transition_seconds
	Router.transition_seconds = 0.0
	Router.scene_changer = func(_s: PackedScene) -> Error: return OK


func after_each() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()
	_host.queue_free()
	if _puppet != null:
		_puppet.leave()
		_puppet.queue_free()
		_puppet = null
	Net.leave()
	Net.last_join = ""
	Session.end_match()
	Session.autosave = true
	Router.scene_changer = _changer
	Router.transition_seconds = _fade
	for n: Node in get_tree().root.get_children():
		if n is KitModal or n is PauseMenu:
			n.queue_free()
	await wait_physics_frames(2)


func _watch(race_over: bool) -> OnlineWatch:
	var w := OnlineWatch.new()
	w.race_over = race_over
	w.navigate = func(r: StringName) -> void: _routes.append(r)
	_host.add_child(w)
	return w


func _modal() -> KitModal:
	for n: Node in get_tree().root.get_children():
		if n is KitModal:
			return n
	return null


func _button(root: Node, text: String) -> Button:
	for n: Node in root.find_children("*", "Button", true, false):
		if (n as Button).text == text:
			return n
	return null


func test_host_leaving_after_the_race_is_only_a_toast() -> void:
	var w := _watch(true)
	w._on_failed("host_left")
	await wait_physics_frames(2)
	assert_null(_modal(), "no 'Partie interrompue' over the podium")
	assert_eq(_routes, [] as Array[StringName], "results stay on screen")
	var stack := get_tree().root.get_node_or_null(^"KitToastStack")
	assert_not_null(stack)
	var found := stack.find_children("*", "Label", true, false).any(func(l: Node) -> bool:
		return (l as Label).text == Txt.Net.HOST_LEFT)
	assert_true(found, "toast: L'hôte a quitté la partie.")


func test_lost_client_is_offered_to_rejoin() -> void:
	Net.last_join = "127.0.0.1:7777"
	var w := _watch(false)
	w._on_failed("host_lost")
	await wait_physics_frames(2)
	var modal := _modal()
	assert_not_null(modal)
	assert_not_null(_button(modal, Txt.Net.REJOIN), "Rejoindre la partie")
	modal.call(&"_finish", true)
	await wait_physics_frames(2)
	assert_eq(_routes, [&"lobby"] as Array[StringName], "back to the online lobby, not the main menu")


func test_drop_bar_hands_a_car_over() -> void:
	var bar := DropBar.new()
	_host.add_child(bar)
	var picked: Array[int] = []
	bar.hand_over.connect(func(s: int) -> void: picked.append(s))
	bar.show_seats({2: ["Max", Color.RED]})
	assert_true(bar.visible)
	var b := _button(bar, Txt.Net.DROP_HAND_OVER)
	assert_not_null(b)
	b.pressed.emit()
	assert_eq(picked, [2] as Array[int])
	bar.show_seats({})
	assert_false(bar.visible, "hidden once nobody is waited for")


func test_host_room_title_is_short() -> void:
	var room := Room.new()
	room.build(true)
	_host.add_child(room)
	var seats := [{"kind": "human", "name": "Léa", "color_index": 0, "ready": true, "open": false, "connected": true},
			{"kind": "remote", "name": "", "color_index": 1, "ready": false, "open": true, "connected": false}]
	var view := {"track_id": "limoilou", "laps": 1, "garage": {}, "in_race": false, "seats": seats}
	var hints := {"code": "", "public": "", "lan": [], "upnp": ""}
	room.refresh(view, 0, hints, Txt.Net.status("hosting"))
	assert_eq(room.code_label.text, Txt.Net.ROOM_OPEN, "no long status as the title")
	hints["lan"] = ["192.168.1.20:7777"]
	room.refresh(view, 0, hints, Txt.Net.status("hosting"))
	assert_eq(room.code_label.text, "192.168.1.20:7777")
	seats[1] = {"kind": "remote", "name": "Max", "color_index": 1, "ready": true, "open": false, "connected": true}
	room.refresh(view, 0, hints, Txt.Net.status("hosting"))
	assert_eq(room.code_label.text, Txt.Net.ROOM_FULL)


func test_host_pause_back_to_lobby_asks_first() -> void:
	assert_eq(Net.host(43900 + randi() % 500), OK)
	Net.set_seats([SeatInfo.human("Léa", 0), SeatInfo.bot("Max", 1)] as Array[SeatInfo])
	Net.set_race("limoilou", 1, {"enabled": false})
	assert_eq(Net.start_match(), "")
	var screen: Node = RaceScene.instantiate()
	_nodes.append(screen)
	add_child(screen)
	await wait_physics_frames(3)
	screen.menus.open_pause()
	await wait_physics_frames(2)
	var menu: Node = null
	for n: Node in get_tree().root.get_children():
		if n is PauseMenu:
			menu = n
	assert_not_null(menu)
	_button(menu, Txt.Net.PAUSE_LOBBY).pressed.emit()
	await wait_physics_frames(2)
	var modal := _modal()
	assert_not_null(modal, "confirmation first")
	assert_true(Session.has_match(), "race still running while the host decides")
	modal.call(&"_finish", false)
	await wait_physics_frames(2)
	assert_true(Session.has_match(), "cancelled: the race goes on")
	assert_true(Net.lobby()["in_race"])


func test_client_told_the_host_stopped_the_race() -> void:
	_puppet = Puppet.new("Inès", 4)
	add_child(_puppet)
	var port := 43400 + randi() % 400
	assert_eq(_puppet.net.host(port), OK)
	assert_eq(await Net.join("127.0.0.1", port), OK)
	await Router.go(&"lobby", {"notice": "host_stopped"})  # what OnlineWatch does on TO_LOBBY
	var screen: Node = LobbyScene.instantiate()
	_nodes.append(screen)
	add_child(screen)
	await wait_physics_frames(4)
	assert_eq(screen.state, "room")
	var stack := get_tree().root.get_node_or_null(^"KitToastStack")
	assert_not_null(stack)
	var found := stack.find_children("*", "Label", true, false).any(func(l: Node) -> bool:
		return (l as Label).text == Txt.Net.HOST_STOPPED)
	assert_true(found, "toast: the host stopped the race")
