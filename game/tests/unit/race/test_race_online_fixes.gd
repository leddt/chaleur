extends GutTest
## Review fixes of the online race screen (wave 3): the plan panel opens once
## per round while other players' plans arrive, the unplan input lock waits
## for our own withdrawal, a waited-for dropped player can still be handed
## to a computer from the action panel, and the host's "Retour au salon"
## asks first.

const RaceScene := preload("res://ui/screens/race.tscn")
const Puppet := preload("res://ui/screens/online/online_puppet.gd")
const DropModal := preload("res://ui/screens/online/drop_modal.gd")

var _screen: Node
var _puppets: Array[Puppet] = []
var _port := 0
var _plans: Dictionary = {}
var _delay := 0.0


func before_each() -> void:
	_port = 44100 + randi() % 900
	_plans.clear()
	_delay = 0.0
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
	for n: Node in get_tree().root.get_children():
		if n is KitModal or n is DropModal:
			n.queue_free()
	await wait_physics_frames(2)


func _puppet(player_name: String, color: int, think: float) -> Puppet:
	var p := Puppet.new(player_name, color)
	p.think = think
	add_child(p)
	_puppets.append(p)
	return p


func _open() -> Node:
	_screen = RaceScene.instantiate()
	add_child(_screen)
	_screen.director.pace = 0.0
	_screen.race_over_handler = func() -> void: pass
	_screen.flow.input_opened.connect(_on_input)
	return _screen


func _engine() -> RaceEngine:
	var b: Object = Session.match_backend()
	return b.call(&"viewer_engine") if Session.is_client() else b.get(&"engine")


## Plays this device's human after [member _delay] seconds (other players'
## plans arrive meanwhile); counts the plan panels opened per round.
func _on_input(kind: String, p: int) -> void:
	if kind == "plan":
		var r: int = _screen.beats.vm.round_number
		_plans[r] = int(_plans.get(r, 0)) + 1
	var wait := _delay
	while wait > 0.0 and is_instance_valid(_screen):
		await get_tree().process_frame
		wait -= get_process_delta_time()
	await get_tree().process_frame
	if not is_instance_valid(_screen) or not Session.is_active() or _screen.input_locked():
		return
	if not Session.waiting_for_local_humans().has(p):
		return
	var cmd := BotDriver.decide(_engine(), p)
	if kind == "plan":
		if not _screen.plan.is_open():
			return
		_screen.plan.set_gear(int(cmd["gear"]))
		_screen.plan.select_cards(cmd["cards"])
		_screen.plan.submit()
	else:
		_screen.resolve.perform(cmd)


func _client_match(host_think: float) -> Puppet:
	var host := _puppet("Inès", 4, host_think)
	assert_eq(host.net.host(_port), OK)
	host.net.set_seats([SeatInfo.human("Inès", 4), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE),
			SeatInfo.bot("Noah", 5)] as Array[SeatInfo])
	host.net.set_race("limoilou", 1, {"enabled": false})
	assert_eq(await Net.join("127.0.0.1", _port), OK)
	Net.set_ready(true)
	await wait_until(func() -> bool: return host.net.start_match() == "", 3.0)
	await wait_until(func() -> bool: return Session.is_client(), 3.0)
	return host


func test_plan_panel_opens_once_per_round_while_others_plan() -> void:
	await _client_match(0.02)
	_delay = 0.4  # Inès and Noah plan while Léa's panel is open
	var screen := _open()
	await wait_until(func() -> bool: return screen.beats.vm.round_number >= 4 or Session.is_finished(), 60.0)
	assert_gt(_plans.size(), 2, "several rounds planned")
	for r: int in _plans:
		assert_eq(_plans[r], 1, "plan panel opened once in round %d" % r)


func test_unplan_lock_waits_for_our_own_withdrawal() -> void:
	await _client_match(30.0)  # Inès never plans: the round stays open
	var screen := _open()
	await wait_until(func() -> bool:
		return Session.phase() == RacePhase.PLAN and not (1 in Session.waiting_for()) and not screen.input_locked(), 20.0)
	assert_false(1 in Session.waiting_for(), "Léa's plan accepted")
	screen.online._on_sent(true)  # "Modifier mon plan" sent
	screen.online._on_events([{"type": "plan_submitted", "p": 2}] as Array[Dictionary])
	assert_true(screen.input_locked(), "another player's batch does not unlock")
	screen.online._on_events([{"type": "plan_withdrawn", "p": 1}] as Array[Dictionary])
	assert_false(screen.input_locked(), "our withdrawal unlocks")


func test_host_can_hand_a_waited_seat_to_a_computer_later() -> void:
	Net.drop_timeout = 30.0
	assert_eq(Net.host(_port), OK)
	Net.set_seats([SeatInfo.human("Léa", 0), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE)] as Array[SeatInfo])
	Net.set_race("limoilou", 1, {"enabled": false})
	var max_p := _puppet("Max", 1, 30.0)  # never plans before dropping
	assert_eq(await max_p.net.join("127.0.0.1", _port), OK)
	max_p.set_ready(true)
	await wait_until(func() -> bool: return Net.start_match() == "", 3.0)
	var screen := _open()
	await wait_until(func() -> bool: return not (0 in Session.waiting_for()), 20.0)
	max_p.leave()
	var found: Array[DropModal] = []
	await wait_until(func() -> bool:
		for n: Node in get_tree().root.get_children():
			if n is DropModal and found.is_empty():
				found.append(n)
		return not found.is_empty(), 5.0)
	assert_false(found.is_empty(), "drop modal")
	found[0].wait_button.pressed.emit()  # "Attendre"
	await wait_physics_frames(3)
	assert_eq(Net.dropped_seats(), [1] as Array[int], "still waited for")
	var action = screen.hud.action
	await wait_until(func() -> bool: return action.primary_button().visible \
			and action.primary_button().text == Txt.Net.DROP_HAND_OVER, 5.0)
	assert_eq(action.primary_button().text, Txt.Net.DROP_HAND_OVER, "takeover offered after Attendre")
	assert_eq((action.get(&"_title") as Label).text, Txt.Net.offline_title(["Max"]))
	action.primary_button().pressed.emit()
	await wait_physics_frames(2)
	assert_true(Session.seat(1).is_bot(), "a computer drives Max's car")
	assert_eq(Net.dropped_seats(), [] as Array[int])
	Net.drop_timeout = 30.0
