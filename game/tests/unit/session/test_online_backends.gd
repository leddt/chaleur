extends GutTest
## RemoteHostBackend / ClientBackend / viewer engine, wired directly (no
## network): messages go through var_to_bytes like on the wire.

const SessionFixture := preload("res://tests/unit/session/session_fixture.gd")
const ViewerEngine := preload("res://session/viewer_engine.gd")
const MatchWire := preload("res://session/match_wire.gd")
const RemoteHostBackend := preload("res://session/remote_host_backend.gd")
const ClientBackend := preload("res://session/client_backend.gd")

const PEER := 77

var host: Node
var client: Node
## Messages the host sent, per peer.
var sent: Dictionary = {}


func _wire_copy(msg: Dictionary) -> Dictionary:
	return bytes_to_var(var_to_bytes(msg))


func _start(garage: String = "off") -> void:
	host = SessionFixture.make_session(self)
	client = SessionFixture.make_session(self)
	sent = {}
	var seats: Array[SeatInfo] = [SeatInfo.bot("Max", 0), SeatInfo.make("Léa", 1, SeatInfo.Kind.REMOTE), SeatInfo.human("Hôte", 2)]
	var to_peer := func(peer: int, msg: Dictionary) -> void:
		if not sent.has(peer):
			sent[peer] = []
		sent[peer].append(_wire_copy(msg))
		if peer == PEER and client.is_client():
			client.match_backend().receive(_wire_copy(msg))
	var wire := func(b: MatchBackend) -> void: b.connect(&"outgoing", to_peer)
	assert_true(host.start_host(SessionFixture.config(1, 21, garage), "limoilou", seats, {1: PEER}, wire))
	var start: Dictionary = sent[PEER][0]
	assert_eq(start["t"], MatchWire.START)
	var to_host := func(msg: Dictionary) -> void:
		host.match_backend().receive(PEER, _wire_copy(msg))
	assert_true(client.start_client(start, func(b: MatchBackend) -> void: b.connect(&"outgoing", to_host)))


func test_start_messages_and_seats() -> void:
	_start()
	assert_true(host.is_host())
	assert_eq(host.local_humans(), [2] as Array[int])
	assert_true(client.is_client())
	assert_eq(client.local_humans(), [1] as Array[int])
	assert_true(client.seat(1).is_human())
	assert_true(client.seat(2).is_remote())
	assert_true(client.seat(0).is_bot())
	assert_false(client.bots_pending())
	assert_false((client.public_snapshot()["config"] as Dictionary).has("seed"), "seed never sent")
	assert_false(host.has_save(), "online matches are not saved")


func test_remote_viewer_never_receives_other_draws() -> void:
	_start()
	SessionFixture.drive(host, 400)
	var own := 0
	for msg: Dictionary in sent[PEER]:
		for ev: Dictionary in msg.get("events", []):
			if ev.has("private_to"):
				if int(ev["private_to"]) == 1:
					assert_true(ev.has("cards"))
					own += 1
				else:
					assert_false(ev.has("cards"), "draw of player %d leaked" % ev["private_to"])
		var snap: Dictionary = msg.get("sync", {}).get("snap", {})
		assert_false(snap.has("secret"))
		assert_eq(int(snap.get("me", {}).get("id", 1)), 1)
	assert_gt(own, 0)


func test_client_submit_round_trip_and_refusal() -> void:
	_start()
	host.run_bots()
	var refused: Array = []
	client.command_refused.connect(func(p: int, res: CmdResult) -> void: refused.append([p, res.reason]))
	var events: Array = []
	client.events_published.connect(func(e: Array[Dictionary]) -> void: events.append_array(e))
	var r: CmdResult = client.submit(1, {"type": "plan", "gear": 9, "cards": []})
	assert_true(r.ok)
	assert_eq(r.reason, &"sent")
	assert_eq(refused, [[1, &"invalid_gear"]])
	assert_eq(client.submit(0, {"type": "boost"}).reason, &"not_your_seat")
	var cmd := BotDriver.decide(client.match_backend().viewer_engine(), 1)
	assert_true(client.check(1, cmd).ok)
	client.submit(1, cmd)
	assert_true(events.any(func(e: Dictionary) -> bool: return e["type"] == "plan_submitted" and e["p"] == 1))
	assert_true(client.public_snapshot()["players"][1]["planned"])


func test_host_refuses_commands_for_seats_the_peer_does_not_own() -> void:
	_start()
	var backend: RemoteHostBackend = host.match_backend()
	backend.receive(PEER, MatchWire.cmd(5, 2, {"type": "unplan"}))
	backend.receive(999, MatchWire.cmd(6, 1, {"type": "unplan"}))
	backend.receive(PEER, {"t": "cmd", "seq": 7, "p": 1, "cmd": {"type": "plan", "gear": [], "cards": []}})
	var refusals: Array = sent[PEER].filter(func(m: Dictionary) -> bool: return m["t"] == MatchWire.REFUSED)
	assert_eq(refusals.map(func(m: Dictionary) -> String: return m["reason"]), ["not_your_seat", "bad_args"])
	assert_eq(sent.get(999, []).map(func(m: Dictionary) -> String: return m["reason"]), ["not_your_seat"])


func test_client_drops_malformed_host_messages() -> void:
	_start()
	var backend: ClientBackend = client.match_backend()
	assert_false(backend.receive({"t": "batch", "events": "x", "sync": {}}))
	assert_false(backend.receive({"t": "sync", "viewer": 0}))
	assert_false(backend.receive({"t": "refused", "p": "1"}))
	assert_eq(client.phase(), RacePhase.PLAN)


func test_viewer_engine_hides_unknown_cards() -> void:
	var engine := RaceEngine.create(RaceConfig.make(["A", "B", "C"], 1, 4), TrackLibrary.load("limoilou").to_race_track(1))
	var view := engine.snapshot(0)
	var ve := ViewerEngine.build(view)
	assert_not_null(ve)
	for p in ve.state.players:
		if p.id == 0:
			assert_eq(p.hand, engine.state.player(0).hand, "own hand exact")
		else:
			assert_true(p.hand.all(func(id: String) -> bool: return id.begins_with("x_")))
			assert_eq(p.hand.size(), engine.state.player(p.id).hand.size())
		assert_true(p.deck.all(func(id: String) -> bool: return id.begins_with("x_")))
	assert_eq(ve.state.config.seed, 0)
	assert_null(ViewerEngine.build({"players": []}))


func test_take_over_and_restore_seat() -> void:
	_start()
	var changed := [0]
	host.seats_changed.connect(func() -> void: changed[0] += 1)
	assert_true(host.take_over_seat(1))
	assert_true(host.seat(1).is_bot())
	assert_eq(changed[0], 1)
	assert_true(host.bots_pending() or not 1 in host.waiting_for())
	assert_false(host.take_over_seat(2), "local human seats are never taken over")
	assert_true(host.restore_remote_seat(1, PEER))
	assert_true(host.seat(1).is_remote())
	var last: Dictionary = sent[PEER].back()
	assert_eq(last["t"], MatchWire.SEATS)
	assert_true(client.seat(1).is_human(), "the client keeps its own seat human")


func test_restart_is_refused_online() -> void:
	_start()
	assert_false(host.restart())
	assert_false(client.restart())


func test_host_device_never_sees_remote_hands() -> void:
	_start()
	assert_false(host.view_snapshot(1).has("me"), "remote seat: public view only")
	assert_false(host.view_snapshot(RaceEngine.OMNISCIENT).has("secret"))
	assert_true(host.view_snapshot(2).has("me"), "the host's own human")
	assert_eq(host.options(1), {})
	assert_false(host.options(2).is_empty())
