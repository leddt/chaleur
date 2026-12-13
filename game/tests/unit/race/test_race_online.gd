extends GutTest
## The race screen in online matches, over real ENet on 127.0.0.1 (Net and
## Session autoloads = this device; the other player is an in-process puppet):
## a client plays a whole race through the screen's own input path (locked
## while its command travels, "En attente de…" while the host's human thinks),
## refusals show their reason, the host sees a drop (badge, modal, takeover),
## and a client losing the host gets a modal and goes back to the menu.

const RaceScene := preload("res://ui/screens/race.tscn")
const Puppet := preload("res://ui/screens/online/online_puppet.gd")
const DropModal := preload("res://ui/screens/online/drop_modal.gd")
const PauseMenu := preload("res://presentation/race/pause_menu.gd")

var _screen: Node
var _puppets: Array[Puppet] = []
var _over := false
var _port := 0
var _inputs: Dictionary = {}
var _seen: Dictionary = {}
var _refused := 0
var _play_on := true


func before_each() -> void:
	_port = 46900 + randi() % 900
	_over = false
	_inputs.clear()
	_seen.clear()
	_refused = 0
	_play_on = true
	Net.lookup_hints = false
	Net.player_name = "Léa"
	Net.color_index = 0
	Session.autosave = false


func after_each() -> void:
	if is_instance_valid(_screen):
		_screen.queue_free()
	_screen = null
	for p in _puppets:
		p.leave()
		p.queue_free()
	_puppets.clear()
	Net.leave()
	Session.end_match()
	Session.autosave = true
	if Session.command_refused.is_connected(_on_refused):
		Session.command_refused.disconnect(_on_refused)
	for n: Node in get_tree().root.get_children():
		if n is KitModal or n is DropModal:
			n.queue_free()
	await wait_physics_frames(2)


func _puppet(player_name: String, color: int, think: float = 0.02) -> Puppet:
	var p := Puppet.new(player_name, color)
	p.think = think
	add_child(p)
	_puppets.append(p)
	return p


## Puppet host (Inès + a computer) and this device as the client on seat 1.
func _client_match(think: float = 0.02) -> Puppet:
	var host := _puppet("Inès", 4, think)
	assert_eq(host.net.host(_port), OK)
	host.net.set_seats([SeatInfo.human("Inès", 4), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE),
			SeatInfo.bot("Noah", 5)] as Array[SeatInfo])
	host.net.set_race("limoilou", 1, {"enabled": false})
	assert_eq(await Net.join("127.0.0.1", _port), OK)
	Net.set_ready(true)
	await wait_until(func() -> bool: return host.net.start_match() == "", 3.0)
	await wait_until(func() -> bool: return Session.is_client(), 3.0)
	assert_true(Session.is_client())
	return host


func _open() -> Node:
	_screen = RaceScene.instantiate()
	add_child(_screen)
	_screen.director.pace = 0.0
	_screen.race_over_handler = func() -> void: _over = true
	_screen.flow.input_opened.connect(_on_input)
	Session.command_refused.connect(_on_refused)
	return _screen


func _on_refused(_p: int, _r: CmdResult) -> void:
	_refused += 1


func _engine() -> RaceEngine:
	var b: Object = Session.match_backend()
	return b.call(&"viewer_engine") if Session.is_client() else b.get(&"engine")


## Plays this device's human exactly as clicks would.
func _on_input(kind: String, p: int) -> void:
	_inputs[kind] = int(_inputs.get(kind, 0)) + 1
	await get_tree().process_frame  # not wait_frames: GUT's awaiter is shared with the test body
	if not _play_on or not is_instance_valid(_screen) or not Session.is_active():
		return
	var cmd := BotDriver.decide(_engine(), p)
	if kind == "plan":
		_screen.plan.set_gear(int(cmd["gear"]))
		_screen.plan.select_cards(cmd["cards"])
		assert_eq(_screen.plan.verdict(), "", "viewer engine agrees with the plan")
		assert_true(_screen.plan.submit())
	else:
		assert_true(_screen.resolve.perform(cmd), "%s: %s" % [kind, cmd])
	if Session.is_client():
		assert_true(_screen.input_locked(), "locked until the host answers")
		assert_eq(_title(), Txt.Net.SENDING_TITLE)
		_seen["sending"] = true


func _title() -> String:
	return (_screen.hud.action.get(&"_title") as Label).text


func _wait_over(limit: float, watch: Callable = Callable()) -> void:
	var start := Time.get_ticks_msec()
	while not _over and Time.get_ticks_msec() - start < limit * 1000.0:
		if watch.is_valid():
			watch.call()
		await wait_physics_frames(3)


func _note_waiting() -> void:
	if is_instance_valid(_screen):
		_seen[_title()] = true
	if is_instance_valid(_screen) and (_title().begins_with("En attente") or _title() == Txt.Net.PLAN_SENT_TITLE):
		_seen["waiting"] = true


func test_client_plays_a_whole_race_through_the_screen() -> void:
	var host := await _client_match(0.15)
	var screen := _open()
	assert_not_null(screen.online, "online helper attached")
	assert_eq(Session.local_humans(), [1] as Array[int])
	await _wait_over(120.0, _note_waiting)
	assert_true(_over, "client race over")
	assert_true(Session.is_finished())
	assert_eq(screen.beats.vm.race_order(), Session.ranking(), "standings end in podium order")
	assert_true(_inputs.has("plan"), "plan panel used")
	assert_true(_seen.has("sending"), "Envoi à l'hôte… shown")
	assert_true(_seen.has("waiting"), "En attente d'Inès… shown")
	assert_eq(_refused, 0, "the host accepted every command")
	assert_true(host.session.is_finished())
	assert_eq(host.session.ranking(), Session.ranking())


func test_client_refusal_unlocks_with_the_reason() -> void:
	await _client_match(5.0)
	var screen := _open()
	_play_on = false
	await wait_until(func() -> bool: return screen.plan.is_open(), 10.0)
	screen.online.awaiting = true
	Session.command_refused.emit(1, CmdResult.fail(&"already_planned"))
	assert_false(screen.input_locked())
	await wait_physics_frames(2)
	assert_not_null(_find_label(get_tree().root.get_node(^"KitToastStack"), Txt.reason(&"already_planned")),
			"toast with the French reason")


func test_host_sees_a_drop_and_hands_the_car_to_a_computer() -> void:
	assert_eq(Net.host(_port), OK)
	Net.set_seats([SeatInfo.human("Léa", 0), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE),
			SeatInfo.bot("Hugo", 3)] as Array[SeatInfo])
	Net.set_race("limoilou", 1, {"enabled": false})
	var max_p := _puppet("Max", 1, 0.3)
	assert_eq(await max_p.net.join("127.0.0.1", _port), OK)
	max_p.set_ready(true)
	await wait_until(func() -> bool: return Net.start_match() == "", 3.0)
	assert_true(Session.is_host())
	var screen := _open()
	await wait_until(func() -> bool:
		_note_waiting()
		return _seen.has("waiting"), 30.0)
	assert_true(_seen.has("waiting"), "En attente de Max… on the host")
	max_p.leave()
	await wait_until(func() -> bool: return screen.online.watch.is_dropped(1), 5.0)
	assert_true(screen.online.watch.is_dropped(1))
	assert_lt(screen.hud.standings.row_of(1).modulate.a, 1.0, "dropped badge dimmed")
	var modal: DropModal = null
	for n: Node in get_tree().root.get_children():
		if n is DropModal:
			modal = n
	assert_not_null(modal, "drop modal on the host")
	modal.bot_button.pressed.emit()
	await wait_physics_frames(2)
	assert_true(Session.seat(1).is_bot(), "a computer drives Max's car")
	assert_false(screen.online.watch.is_dropped(1))
	await _wait_over(120.0)
	assert_true(_over, "race finished with the computer")


## The host leaves mid-race: its goodbye ("host_left") arrives before the
## link drops; modal, then the online lobby screen (not the main menu).
func test_client_losing_the_host_goes_back_to_the_menu() -> void:
	var host := await _client_match(5.0)
	var screen := _open()
	var routes: Array[StringName] = []
	screen.online.watch.navigate = func(r: StringName) -> void: routes.append(r)
	await wait_physics_frames(10)
	host.leave()
	var found: Array[KitModal] = []
	await wait_until(func() -> bool:
		for n: Node in get_tree().root.get_children():
			if n is KitModal and found.is_empty():
				found.append(n)
		return not found.is_empty(), 5.0)
	var modal: KitModal = found[0] if not found.is_empty() else null
	assert_not_null(modal, "connection lost modal")
	assert_not_null(_find_label(modal, Txt.Net.error("host_left")), "the host said goodbye")
	assert_true(screen.director.held, "race held behind the modal")
	modal.call(&"_finish", true)
	await wait_physics_frames(2)
	assert_eq(routes, [&"lobby"] as Array[StringName])


func test_online_pause_menu_choices() -> void:
	var menu: Control = PauseMenu.new()
	menu.call(&"_build", false, &"host")
	add_child_autofree(menu)
	assert_not_null(_find_label(menu, Txt.Net.PAUSE_LOBBY, true))
	assert_not_null(_find_label(menu, Txt.Net.PAUSE_LEAVE, true))
	assert_null(_find_label(menu, Txt.UI.SETTINGS, true), "no Options while the race goes on")
	var client: Control = PauseMenu.new()
	client.call(&"_build", false, &"client")
	add_child_autofree(client)
	assert_null(_find_label(client, Txt.Net.PAUSE_LOBBY, true), "only the host sends everyone back")


func _find_label(root: Node, text: String, buttons: bool = false) -> Node:
	for n: Node in root.find_children("*", "Label" if not buttons else "Button", true, false):
		if (n as Variant).text == text:
			return n
	return null
