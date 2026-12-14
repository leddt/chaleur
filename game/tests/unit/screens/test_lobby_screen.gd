extends GutTest
## The online lobby screen on the real Net autoload over ENet on 127.0.0.1,
## other players being in-process puppets (online_puppet.gd): hosting,
## seat edits, the "Lancer" blocker, ready, kick, joining, cancel, errors.

const LobbyScene := preload("res://ui/screens/lobby.tscn")
const Logic := preload("res://ui/screens/online/lobby_logic.gd")
const Puppet := preload("res://ui/screens/online/online_puppet.gd")
const DriverRow := preload("res://ui/screens/common/driver_row.gd")

var _screen: Node
var _puppets: Array[Puppet] = []
var _changer: Callable
var _routes: Array[StringName] = []
var _port := 0
var _fade := 0.0


func before_each() -> void:
	_port = 46000 + randi() % 900
	Net.lookup_hints = false
	_routes.clear()
	_changer = Router.scene_changer
	_fade = Router.transition_seconds
	Router.transition_seconds = 0.0
	Router.scene_changer = func(_s: PackedScene) -> Error:
		_routes.append(Router.current_route)
		return OK
	Session.autosave = false


func after_each() -> void:
	for p in _puppets:
		p.leave()
		p.queue_free()
	_puppets.clear()
	Net.leave()
	if is_instance_valid(_screen):
		_screen.queue_free()
	Router.scene_changer = _changer
	Router.transition_seconds = _fade
	Session.end_match()
	Session.autosave = true
	await wait_physics_frames(2)


func _open() -> Node:
	_screen = LobbyScene.instantiate()
	add_child(_screen)
	await wait_physics_frames(2)
	_screen.entry.name_edit.text = "Léa"
	return _screen


func _puppet(player_name: String, color: int) -> Puppet:
	var p := Puppet.new(player_name, color)
	add_child(p)
	_puppets.append(p)
	return p


func _rows() -> Array:
	return _screen.room.table.rows_box.get_children().filter(func(c: Node) -> bool: return c is DriverRow)


func test_entry_errors_in_french() -> void:
	var screen := await _open()
	assert_eq(screen.state, "entry")
	screen.entry.name_edit.text = "  "
	screen.join_game("127.0.0.1")
	assert_eq(screen.entry.error_label.text, Txt.Net.error("name_empty"))
	screen.entry.name_edit.text = "Léa"
	screen.join_game("pas un code")
	assert_true(screen.entry.error_panel.visible)
	assert_eq(screen.entry.error_label.text, Txt.Net.error("address_invalid"))
	screen.join_game("")
	assert_eq(screen.entry.error_label.text, Txt.Net.JOIN_EMPTY)
	assert_false(Net.is_online())


func test_route_error_param_is_shown() -> void:
	for key: String in ["version_mismatch", "lobby_full", "host_lost", "connect_timeout"]:
		var screen := await _open()
		screen.show_entry(Txt.Net.error(key), key)
		assert_eq(screen.entry.error_label.text, Txt.Net.error(key), key)
		assert_false(screen.entry.error_label.text.contains("_"), "never a key: " + key)
		screen.queue_free()
		await wait_physics_frames(1)


func test_host_seats_ready_kick_and_start() -> void:
	var saved: Dictionary = Settings.online_identity
	var screen := await _open()
	screen.host_game(false, "", _port)
	assert_eq(screen.state, "room")
	assert_true(Net.is_host())
	assert_eq(_rows().size(), 2, "host + one open online seat")
	assert_eq(screen.room.start_button.disabled_reason(), Txt.Net.start_blocker("open", ""))
	screen.room.table.add_buttons["bot"].pressed.emit()
	assert_eq(Net.lobby()["seats"].size(), 3)
	assert_eq(Net.lobby()["seats"][2]["kind"], "bot")
	(_rows()[2] as DriverRow).level_option.item_selected.emit(2)
	assert_eq(int(Net.lobby()["seats"][2]["bot_level"]), 2, "Équilibré → Agressif")
	(_rows()[2] as DriverRow).handicap_option.item_selected.emit(1)
	assert_eq(int(Net.lobby()["seats"][2]["handicap"]), 1)
	(_rows()[1] as DriverRow).handicap_option.item_selected.emit(2)
	assert_eq(int(Net.lobby()["seats"][1]["handicap"]), 2, "an online place too")
	assert_eq(int(Net.lobby()["seats"][2]["handicap"]), 1, "others keep theirs")
	var max_p := _puppet("Max", 1)
	assert_eq(await max_p.net.join("127.0.0.1", _port), OK)
	await wait_until(func() -> bool: return Net.lobby()["seats"][1]["name"] == "Max", 2.0)
	await wait_physics_frames(2)
	assert_eq((_rows()[1] as DriverRow).name_label.text, "Max")
	assert_false((_rows()[1] as DriverRow).name_edit.visible, "the player's name is theirs")
	assert_eq((_rows()[1] as DriverRow).data["action"], "kick")
	# The computer added above is also « Max »: two drivers, one name.
	assert_eq(screen.room.start_button.disabled_reason(), Txt.UI.setup_error_name_twice("Max"), "as the local setup")
	assert_eq(Net.start_match(), "name_taken")
	screen.room.table.name_committed.emit(2, "Robo")
	assert_eq(Net.lobby()["seats"][2]["name"], "Robo")
	assert_eq(screen.room.start_button.disabled_reason(), Txt.Net.start_blocker("not_ready", "Max"))
	max_p.set_ready(true)
	await wait_until(func() -> bool: return screen.room.start_button.disabled_reason() == "", 2.0)
	assert_eq(screen.room.footer.status_text(), Txt.Net.ALL_READY)
	var why := [""]
	max_p.net.failed.connect(func(k: String) -> void: why[0] = k)
	screen.kick(1)
	await wait_until(func() -> bool: return why[0] != "", 3.0)
	assert_eq(why[0], "kicked")
	assert_eq(Txt.Net.error(why[0]), "L'hôte t'a retiré du salon.")
	await wait_until(func() -> bool: return bool(Net.lobby()["seats"][1]["open"]), 3.0)
	assert_true(bool(Net.lobby()["seats"][1]["open"]), "the seat reopens")
	(_rows()[2] as DriverRow).action_button.pressed.emit()
	assert_eq(Net.lobby()["seats"].size(), 2, "computer removed")
	assert_eq(int(Net.lobby()["seats"][1]["handicap"]), 2, "handicaps follow their seats")
	screen.room.race_changed.emit("orsainville", 3, Logic.garage_of("draft"))
	assert_eq(Net.lobby()["track_id"], "orsainville")
	assert_eq(int(Net.lobby()["laps"]), 3)
	assert_true(bool(Net.lobby()["garage"]["enabled"]))
	screen.room.course.advanced_box.toggled.emit(true)
	assert_true(bool(Net.lobby()["garage"]["advanced"]), "card sets from the shared Garage panel")
	screen.room.table.add_buttons["human"].pressed.emit()
	assert_eq(Net.lobby()["seats"][2]["kind"], "human", "a second human on this device")
	var host_row := _rows()[0] as DriverRow
	host_row.name_edit.text = "Léa H."
	host_row.name_edit.text_submitted.emit("Léa H.")
	assert_eq(Net.lobby()["seats"][0]["name"], "Léa H.")
	assert_eq(Net.player_name, "Léa H.")
	assert_eq(Settings.online_identity["name"], "Léa H.", "remembered like the entry field")
	Settings.online_identity = saved


func test_client_joins_readies_and_sees_host_leave() -> void:
	var host := _puppet("Inès", 4)
	assert_eq(host.net.host(_port), OK)
	host.net.set_seats([SeatInfo.human("Inès", 4), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE),
			SeatInfo.bot("Noah", 5)] as Array[SeatInfo])
	var screen := await _open()
	await screen.join_game("127.0.0.1:%d" % _port)
	assert_eq(screen.state, "room")
	assert_false(screen.room.is_host)
	await wait_physics_frames(3)
	assert_eq(_rows().size(), 3)
	assert_eq((_rows()[1] as DriverRow).data["tag"], Txt.Net.YOU)
	assert_eq((_rows()[0] as DriverRow).data["kind"], "remote", "the host's human is remote here")
	assert_false(screen.room.table.show_actions, "clients cannot remove seats")
	assert_true(screen.room.table.add_buttons.is_empty(), "nor add any")
	assert_false((_rows()[0] as DriverRow).name_edit.visible, "nor rename others")
	assert_false((_rows()[2] as DriverRow).handicap_option.visible)
	assert_true((_rows()[1] as DriverRow).name_edit.visible, "but its own name is a field")
	screen.room.ready_button.button_pressed = true
	await wait_until(func() -> bool: return bool(host.net.lobby()["seats"][1]["ready"]), 2.0)
	assert_true(bool(host.net.lobby()["seats"][1]["ready"]))
	await wait_until(func() -> bool: return screen.room.ready_button.text == Txt.Net.READY_OFF, 2.0)
	host.leave()
	await wait_until(func() -> bool: return screen.state == "entry", 3.0)
	assert_eq(screen.state, "entry")
	assert_eq(screen.entry.error_label.text, Txt.Net.error("host_left"))
	assert_eq(screen.entry.error_title.text, Txt.Net.LOST_TITLE)
	assert_eq(screen.entry.join_edit.text, "127.0.0.1:%d" % _port, "join address kept for a new try")


func test_cancel_while_connecting() -> void:
	var screen := await _open()
	screen.join_game("127.0.0.1:%d" % _port)  # nobody listens there
	await wait_physics_frames(2)
	assert_eq(screen.state, "busy")
	assert_eq(screen.busy.title_text(), Txt.Net.CONNECTING_TITLE)
	screen.busy.cancel_button.pressed.emit()
	assert_eq(screen.state, "entry")
	assert_false(screen.entry.error_panel.visible, "a cancel is not an error")
	assert_false(Net.is_online())


func test_match_start_routes_everyone() -> void:
	var screen := await _open()
	screen.host_game(false, "", _port)
	Net.set_seats([SeatInfo.human("Léa", 0), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE)] as Array[SeatInfo])
	var max_p := _puppet("Max", 1)
	assert_eq(await max_p.net.join("127.0.0.1", _port), OK)
	max_p.set_ready(true)
	await wait_until(func() -> bool: return screen.room.start_button.disabled_reason() == "", 2.0)
	screen.start()
	await wait_until(func() -> bool: return Router.current_route == &"race", 3.0)
	assert_eq(Router.current_route, &"race")
	assert_true(Session.is_host())
	await wait_until(func() -> bool: return max_p.session.is_client(), 2.0)
	assert_true(max_p.session.is_client())


func test_client_renames_and_recolours_itself() -> void:
	var saved: Dictionary = Settings.online_identity
	var host := _puppet("Inès", 4)
	assert_eq(host.net.host(_port), OK)
	host.net.set_seats([SeatInfo.human("Inès", 4), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE),
			SeatInfo.bot("Noah", 5)] as Array[SeatInfo])
	var screen := await _open()
	await screen.join_game("127.0.0.1:%d" % _port)
	await wait_until(func() -> bool: return _rows().size() == 3, 2.0)
	var mine := _rows()[1] as DriverRow
	assert_eq(int(host.net.lobby()["seats"][1]["color_index"]), 0)
	# Rename, then recolour before the host answered: both must arrive.
	mine.name_edit.text = "Léa B."
	mine.name_edit.text_submitted.emit("Léa B.")
	screen.room.table.color_pressed.emit(1)
	var both := func() -> bool:
		var seat: Dictionary = host.net.lobby()["seats"][1]
		return seat["name"] == "Léa B." and int(seat["color_index"]) == 1
	await wait_until(both, 2.0)
	assert_eq(host.net.lobby()["seats"][1]["name"], "Léa B.")
	assert_eq(int(host.net.lobby()["seats"][1]["color_index"]), 1, "next free colour (4 and 5 taken)")
	# Kept once the host's view shows it (not when sent).
	await wait_until(func() -> bool: return Settings.online_identity == {"name": "Léa B.", "color": 1}, 2.0)
	assert_eq(Settings.online_identity, {"name": "Léa B.", "color": 1})
	assert_eq(screen.entry.player_name(), "Léa B.", "the entry follows for the next visit")
	await wait_until(func() -> bool: return mine.data["name"] == "Léa B.", 2.0)
	assert_eq(mine.data["name"], "Léa B.", "the host's broadcast reaches the table")
	mine.name_edit.text = "  "
	mine.name_edit.text_submitted.emit("  ")
	await wait_physics_frames(2)
	assert_eq(mine.name_edit.text, "Léa B.", "an empty name is not sent")
	Settings.online_identity = saved
