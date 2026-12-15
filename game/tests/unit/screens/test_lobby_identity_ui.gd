extends GutTest
## A client's own name / colour in the lobby room (lobby_room.gd,
## lobby_identity.gd, DESIGN §17): the identity on its way survives
## unrelated refreshes, quick clicks build on it, and it is kept (Net,
## Settings, entry field) only once the host's view shows it; a refusal comes
## back with its reason. The ENet part runs the real Net autoload against an
## in-process host puppet (online_puppet.gd).

const LobbyScene := preload("res://ui/screens/lobby.tscn")
const Room := preload("res://ui/screens/online/lobby_room.gd")
const Puppet := preload("res://ui/screens/online/online_puppet.gd")
const DriverRow := preload("res://ui/screens/common/driver_row.gd")

var _screen: Node
var _puppets: Array[Puppet] = []
var _port := 0
var _saved: Dictionary = {}
var _last_join := ""


func before_each() -> void:
	_port = 47000 + randi() % 900
	Net.lookup_hints = false
	_saved = Settings.online_identity
	_last_join = Net.last_join


func after_each() -> void:
	for p in _puppets:
		p.leave()
		p.queue_free()
	_puppets.clear()
	Net.leave()
	if is_instance_valid(_screen):
		_screen.queue_free()
	Settings.online_identity = _saved
	Net.last_join = _last_join
	await wait_physics_frames(2)


func _view(my_name: String, my_color: int) -> Dictionary:
	return {"track_id": "limoilou", "track_name": "Limoilou", "track_builtin": true, "laps": 0,
		"garage": {"enabled": false}, "in_race": false, "seats": [
		{"kind": "human", "name": "Inès", "color_index": 4, "bot_level": 1, "handicap": 0, "ready": true, "open": false, "connected": true},
		{"kind": "remote", "name": my_name, "color_index": my_color, "bot_level": 1, "handicap": 0, "ready": false, "open": false, "connected": true},
		{"kind": "bot", "name": "Noah", "color_index": 1, "bot_level": 1, "handicap": 0, "ready": true, "open": false, "connected": true},
	]}


func test_pending_identity_survives_refreshes_and_builds_on_itself() -> void:
	var room := Room.new()
	room.build(false)
	add_child_autofree(room)
	var sent: Array = []
	var confirmed: Array = []
	room.identity_changed.connect(func(n: String, c: int) -> void: sent.append([n, c]))
	room.identity_confirmed.connect(func(n: String, c: int) -> void: confirmed.append([n, c]))
	room.refresh(_view("Léa", 0), 1, {}, "")
	room.table.name_committed.emit(1, "Léa B.")
	assert_eq(sent, [["Léa B.", 0]])
	assert_true(room.has_pending())
	# An unrelated refresh (hints, status, a broadcast sent before the host read us).
	room.refresh(_view("Léa", 0), 1, {}, "")
	assert_true(room.has_pending(), "kept until a view shows it")
	room.table.color_pressed.emit(1)
	room.table.color_pressed.emit(1)
	assert_eq(sent[1], ["Léa B.", 2], "the new name is not lost (1 is Noah's)")
	assert_eq(sent[2], ["Léa B.", 3], "a second click starts from the colour sent")
	assert_eq(confirmed, [])
	room.refresh(_view("Léa B.", 3), 1, {}, "")
	assert_false(room.has_pending())
	assert_eq(confirmed, [["Léa B.", 3]], "accepted: the screen keeps it")
	room.table.name_committed.emit(1, "Zoé")
	room.clear_pending()   # the host refused it
	room.table.color_pressed.emit(1)
	assert_eq(sent[-1], ["Léa B.", 5], "after a refusal: from the view again (4 is Inès's)")


func test_refused_identity_is_never_kept() -> void:
	var host := Puppet.new("Inès", 4)
	add_child(host)
	_puppets.append(host)
	assert_eq(host.net.host(_port), OK)
	host.net.set_seats([SeatInfo.human("Inès", 4), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE),
			SeatInfo.bot("Noah", 5)] as Array[SeatInfo])
	Settings.online_identity = {"name": "Léa", "color": 0}
	_screen = LobbyScene.instantiate()
	add_child(_screen)
	await wait_physics_frames(2)
	_screen.entry.name_edit.text = "Léa"
	await _screen.join_game("127.0.0.1:%d" % _port)
	var rows := func() -> Array: return _screen.room.table.rows_box.get_children()
	await wait_until(func() -> bool: return rows.call().size() == 3, 2.0)
	var mine := rows.call()[1] as DriverRow
	mine.name_edit.text = "noah"
	mine.name_edit.text_submitted.emit("noah")   # the computer's name: refused
	assert_true(_screen.room.has_pending())
	await wait_until(func() -> bool: return not _screen.room.has_pending(), 2.0)
	assert_false(_screen.room.has_pending(), "the refusal clears it")
	assert_eq(host.net.lobby()["seats"][1]["name"], "Léa")
	assert_eq(Net.player_name, "Léa", "Net back to the host's view")
	assert_eq(Settings.online_identity, {"name": "Léa", "color": 0}, "never saved")
	assert_eq(_screen.entry.player_name(), "Léa")
	await wait_physics_frames(2)
	assert_eq(mine.name_edit.text, "Léa", "the table shows the host's value again")
	var stack := get_tree().root.get_node_or_null(^"KitToastStack")
	assert_not_null(stack)
	var found := stack.find_children("*", "Label", true, false).any(func(l: Node) -> bool:
		return (l as Label).text == Txt.Net.error("name_taken"))
	assert_true(found, "toast: why it was refused")
