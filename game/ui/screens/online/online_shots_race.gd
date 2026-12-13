extends RefCounted
## Online race / garage screenshots for online_shots.gd: this window as a
## client (plan, "Envoi à l'hôte…", "En attente d'Inès…", a checklist, host
## lost with "Rejoindre la partie"), as the host (waiting on a remote
## player, "Retour au salon" confirmation, drop modal, waiting for a dropped
## player with "Confier à un ordinateur", takeover), a client's Garage
## draft waiting on a remote picker, and the client told the host stopped.

const GarageState := preload("res://ui/screens/common/garage_state.gd")

var d: Node ## online_shots.gd
var _decide := true


static func run(driver: Node) -> void:
	var r: RefCounted = load("res://ui/screens/online/online_shots_race.gd").new()
	r.set(&"d", driver)
	await r.call(&"_client_race")
	await r.call(&"_host_race")
	await r.call(&"_garage")


func _client_race() -> void:
	var host: Node = d.add_puppet("Inès", 4)
	host.think = 8.0
	var port: int = d.port + 2
	host.net.call(&"host", port)
	host.net.call(&"set_seats", [SeatInfo.human("Inès", 4), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE),
			SeatInfo.bot("Noah", 5)] as Array[SeatInfo])
	host.net.call(&"set_race", "limoilou", 1, {"enabled": false})
	await _join_as_client(port, host)
	var screen := await _race_screen()
	await _until(func() -> bool: return screen.plan.is_open(), 15.0)
	_prepare_plan(screen, Session.local_humans()[0])
	await d.wait(0.5)
	await d.shot("14_race_client_plan")
	screen.plan.submit()
	await d.shot("15_race_client_sending")
	await d.wait(0.6)
	await d.shot("16_race_client_waiting_host_player")
	host.think = 0.6
	screen.flow.input_opened.connect(func(kind: String, p: int) -> void: _play(screen, kind, p))
	await _until(func() -> bool: return screen.resolve.current_mode != "", 60.0)
	_decide = false
	await d.wait(0.8)
	await d.shot("17_race_client_checklist")
	host.net.get(&"transport").close()  # the host's game crashes (no goodbye)
	await d.wait(1.0)
	await d.shot("18_race_client_host_lost")
	for m: Node in d.get_tree().root.get_children():
		if m is KitModal:
			m.call(&"_finish", false)
	await _until(func() -> bool: return Router.current_route == &"lobby", 5.0)
	d.cleanup()


func _host_race() -> void:
	_decide = true
	var port: int = d.port + 3
	await d.open(&"lobby")
	var lobby: Node = d.lobby()
	lobby.entry.name_edit.text = "Léa"
	lobby.host_game(false, "", port)
	Net.set_seats([SeatInfo.human("Léa", 0), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE),
			SeatInfo.bot("Hugo", 3)] as Array[SeatInfo])
	Net.set_race("limoilou", 1, {"enabled": false})
	var max_p: Node = await d.join("Max", 1, port)
	max_p.think = 60.0
	max_p.set_ready(true)
	await _until(func() -> bool: return Net.start_match() == "", 5.0)
	var screen := await _race_screen()
	screen.flow.input_opened.connect(func(kind: String, p: int) -> void: _play(screen, kind, p))
	await _until(func() -> bool: return not screen.online.waiting_remote().is_empty() and not screen.director.is_busy(), 20.0)
	await d.wait(0.6)
	await d.shot("19_race_host_waiting_remote")
	screen.menus.open_pause()
	await d.wait(0.4)
	for m: Node in d.get_tree().root.get_children():
		if m.has_signal(&"chosen"):
			for b: Node in m.find_children("*", "Button", true, false):
				if (b as Button).text == Txt.Net.PAUSE_LOBBY:
					(b as Button).pressed.emit()
	await d.wait(0.5)
	await d.shot("20_race_host_pause_lobby_confirm")
	for m: Node in d.get_tree().root.get_children():
		if m is KitModal:
			m.call(&"_finish", false)
	await d.wait(0.4)
	max_p.leave()
	await d.wait(0.8)
	await d.shot("21_race_host_drop_modal")
	for m: Node in d.get_tree().root.get_children():
		if m.has_method(&"dismiss") and m.get(&"wait_button") != null:
			(m.get(&"wait_button") as KitButton).pressed.emit()
	await d.wait(1.5)
	await d.shot("22_race_host_waiting_dropped")
	var hand_over: KitButton = screen.hud.action.primary_button()
	if hand_over.text == Txt.Net.DROP_HAND_OVER:
		hand_over.pressed.emit()
	await d.wait(1.2)
	await d.shot("23_race_host_bot_took_over")
	_decide = false
	d.cleanup()
	await d.open(&"main_menu")


func _garage() -> void:
	var host: Node = d.add_puppet("Inès", 4)
	host.think = 60.0
	var port: int = d.port + 4
	host.net.call(&"host", port)
	host.net.call(&"set_seats", [SeatInfo.human("Inès", 4), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE),
			SeatInfo.bot("Noah", 5)] as Array[SeatInfo])
	host.net.call(&"set_race", "limoilou", 1, {"enabled": true, "regular": true, "advanced": false, "quick_start": false})
	await _join_as_client(port, host)
	await d.wait(1.5)
	var screen: Node = d.get_tree().current_scene
	if screen.get(&"intro") != null:
		screen.intro.close()
	await _until(func() -> bool: return _garage_step(d.get_tree().current_scene), 30.0)
	await d.wait(0.8)
	await d.shot("24_garage_client_remote_picker")
	host.net.call(&"return_to_lobby")
	await _until(func() -> bool: return Router.current_route == &"lobby", 5.0)
	await d.wait(0.8)
	await d.shot("25_lobby_client_host_stopped")
	d.cleanup()
	await d.open(&"main_menu")


## Picks for this window's human when asked; true once a remote player picks.
func _garage_step(g: Node) -> bool:
	if g == null or g.get(&"draft") == null or Session.phase() != RacePhase.DRAFT:
		return false
	var picker := GarageState.picker()
	var s := Session.seat(picker)
	if s == null:
		return false
	if picker in Session.waiting_for_local_humans() and g.call(&"_human_picking"):
		g.call(&"pick", str(BotDriver.decide(_engine(), picker).get("card", "")))
	return s.is_remote()


func _join_as_client(port: int, host: Node) -> void:
	await d.open(&"lobby")
	var lobby: Node = d.lobby()
	lobby.entry.name_edit.text = "Léa"
	await lobby.join_game("127.0.0.1:%d" % port)
	Net.set_ready(true)
	await _until(func() -> bool: return host.net.call(&"start_match") == "", 5.0)


func _race_screen() -> Node:
	await _until(func() -> bool: return d.get_tree().current_scene != null and d.get_tree().current_scene.get(&"flow") != null, 10.0)
	var screen: Node = d.get_tree().current_scene
	screen.director.pace = 0.4
	return screen


func _engine() -> RaceEngine:
	var b: Object = Session.match_backend()
	return b.call(&"viewer_engine") if Session.is_client() else b.get(&"engine")


func _prepare_plan(screen: Node, p: int) -> void:
	var cmd := BotDriver.decide(_engine(), p)
	screen.plan.set_gear(int(cmd["gear"]))
	screen.plan.select_cards(cmd["cards"])


## Plays this window's human through the screen's own input path.
func _play(screen: Node, kind: String, p: int) -> void:
	await d.wait(0.3)
	if not _decide or not is_instance_valid(screen) or not Session.is_active():
		return
	if kind == "plan":
		_prepare_plan(screen, p)
		screen.plan.submit()
	elif screen.resolve.current_mode != "":
		screen.resolve.perform(BotDriver.decide(_engine(), p))


func _until(cond: Callable, seconds: float) -> bool:
	var t := 0.0
	while t < seconds:
		if cond.call():
			return true
		await d.wait(0.1)
		t += 0.1
	push_warning("online_shots: condition not reached")
	return false
