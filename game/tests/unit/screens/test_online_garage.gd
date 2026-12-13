extends GutTest
## The online Garage screen as a client (puppet host over ENet): the banner
## names the remote picker, a sent pick locks the market until the host
## answers, the review readies through the screen, and PLAN leaves for the
## race. Also: online results without a finished match never fake a race.

const GarageScene := preload("res://ui/screens/online/online_garage.tscn")
const Puppet := preload("res://ui/screens/online/online_puppet.gd")
const GarageState := preload("res://ui/screens/common/garage_state.gd")
const Routes := preload("res://ui/screens/online/online_routes.gd")

var _screen: Node
var _host: Puppet
var _changer: Callable
var _fade := 0.0
var _port := 0


func before_each() -> void:
	_port = 47800 + randi() % 900
	Net.lookup_hints = false
	Net.player_name = "Léa"
	Session.autosave = false
	_changer = Router.scene_changer
	_fade = Router.transition_seconds
	Router.transition_seconds = 0.0
	Router.scene_changer = func(_s: PackedScene) -> Error: return OK


func after_each() -> void:
	if is_instance_valid(_screen):
		_screen.queue_free()
	if _host != null:
		_host.leave()
		_host.queue_free()
		_host = null
	Net.leave()
	Session.end_match()
	Session.autosave = true
	Router.scene_changer = _changer
	Router.transition_seconds = _fade
	await wait_physics_frames(2)


func test_client_drafts_with_a_remote_picker() -> void:
	_host = Puppet.new("Inès", 4)
	_host.think = 0.05
	# Inès' draft picks are held until the banner has been checked (no frame
	# sampling race): the puppet only plays once seen["banner"] is set.
	_host.autoplay = false
	add_child(_host)
	assert_eq(_host.net.host(_port), OK)
	_host.net.set_seats([SeatInfo.human("Inès", 4), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE),
			SeatInfo.bot("Noah", 5)] as Array[SeatInfo])
	_host.net.set_race("limoilou", 1, {"enabled": true, "regular": true, "advanced": false, "quick_start": false})
	assert_eq(await Net.join("127.0.0.1", _port), OK)
	Net.set_ready(true)
	await wait_until(func() -> bool: return _host.net.start_match() == "", 3.0)
	await wait_until(func() -> bool: return Session.is_client(), 3.0)
	assert_eq(Routes.entry_route(), Routes.GARAGE, "online draft uses the online garage")
	_screen = GarageScene.instantiate()
	add_child(_screen)
	await wait_physics_frames(3)
	if _screen.intro != null:
		_screen.intro.close()
	var seen := {}
	var start := Time.get_ticks_msec()
	while Session.phase() in [RacePhase.DRAFT, RacePhase.GARAGE_REVIEW] and Time.get_ticks_msec() - start < 40000:
		_host.autoplay = seen.has("banner") or _host.session.phase() != RacePhase.DRAFT
		await wait_physics_frames(2)
		var me: int = Session.local_humans()[0]
		var picker := GarageState.picker()
		if Session.phase() == RacePhase.DRAFT and picker >= 0 and Session.seat(picker).is_remote():
			if (_screen.draft.get(&"_who") as Label).text == Txt.Net.waiting_remote(["Inès"]):
				seen["banner"] = true
		if Session.phase() == RacePhase.DRAFT and _screen.call(&"_human_picking"):
			var cmd := BotDriver.decide(Session.match_backend().viewer_engine(), me)
			_screen.pick(str(cmd["card"]))
			assert_true(_screen.sent, "locked until the host answers")
			assert_false(_screen.call(&"_human_picking"))
			seen["picked"] = true
		elif Session.phase() == RacePhase.GARAGE_REVIEW and me in Session.waiting_for() and not _screen.sent \
				and _screen.review.visible:
			_screen.review.ready_pressed.emit(me)
			seen["ready"] = true
	assert_true(seen.has("banner"), "En attente d'Inès… while she picks")
	assert_true(seen.has("picked"))
	assert_true(seen.has("ready"))
	assert_eq(Session.phase(), RacePhase.PLAN)
	await wait_until(func() -> bool: return Router.current_route == &"race", 3.0)
	assert_eq(Router.current_route, &"race", "leaves for the race")


func test_online_results_without_a_finished_match_leaves() -> void:
	Routes.ensure()
	assert_true(Router.can_go(Routes.RESULTS))
	var scene: PackedScene = load("res://ui/screens/online/online_results.tscn")
	_screen = scene.instantiate()
	add_child(_screen)
	await wait_physics_frames(3)
	assert_true(_screen.get(&"_invalid"), "no mock race behind an online results screen")
	assert_false(Session.has_match())
	await wait_until(func() -> bool: return Router.current_route == &"main_menu", 3.0)
	assert_eq(Router.current_route, &"main_menu")
