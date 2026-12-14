extends GutTest
## Online races over real ENet on 127.0.0.1 in one process. Remote humans are
## driven by BotDriver through the ClientBackend (decisions taken on the
## client's viewer engine, checked against the host engine). Both sides must
## end with the same public state, and clients never see a hidden card.

const NetLoop := preload("res://tests/unit/net/net_loop.gd")
const NetProtocol := preload("res://net/net_protocol.gd")
const NetTransport := preload("res://net/net_transport.gd")
const MatchWire := preload("res://session/match_wire.gd")

var loop: NetLoop


func before_each() -> void:
	loop = NetLoop.new(self, 46000 + randi() % 1500)


func after_each() -> void:
	loop.close()


func _remote() -> SeatInfo:
	return SeatInfo.make("", 0, SeatInfo.Kind.REMOTE)


## Lobby with [param seats], clients join and get ready, host starts.
func _start(seats: Array[SeatInfo], names: Array[String], garage: Dictionary = {"enabled": false}) -> void:
	assert_eq(loop.host.set_seats(seats), "")
	loop.host.set_race("limoilou", 1, garage)
	for n in names:
		var c: NetLoop.NetClient = loop.add_client(self, n, 0)
		assert_true(loop.pump_until(func() -> bool: return c.seat >= 0), "%s welcomed" % n)
	assert_eq(loop.host.start_match(5), "not_ready")
	for c: NetLoop.NetClient in loop.clients:
		c.set_ready(true)
	assert_true(loop.pump_until(func() -> bool: return loop.host.lobby.can_start() == ""))
	assert_eq(loop.host.start_match(5), "")
	for cs: Node in loop.client_sessions:
		assert_true(loop.pump_until(func() -> bool: return cs.has_match()), "client match opened")


func _assert_same_end() -> void:
	assert_true(loop.host_session.is_finished(), "host finished")
	for i in loop.client_sessions.size():
		var cs: Node = loop.client_sessions[i]
		var seat: int = loop.clients[i].seat
		assert_true(loop.pump_until(func() -> bool: return cs.is_finished()), "client finished")
		assert_eq_deep(cs.public_snapshot(), loop.host_session.public_snapshot())
		assert_eq(cs.ranking(), loop.host_session.ranking())
		assert_eq(cs.stats(), loop.host_session.stats())
		_assert_no_hidden_cards(loop.inbox[i], seat)
		assert_eq(loop.clients[i].rejected, 0)


func test_full_race_bots_and_remote_human() -> void:
	_start([SeatInfo.bot("Max", 0), _remote(), SeatInfo.bot("Zoé", 2, SeatInfo.AGGRESSIVE)] as Array[SeatInfo], ["Léa"])
	var c: NetLoop.NetClient = loop.clients[0]
	assert_eq(c.seat, 1)
	assert_eq(int(c.lobby_view["seats"][1]["color_index"]), 1, "colour 0 taken by Max → 1")
	var cs: Node = loop.client_sessions[0]
	assert_true(cs.is_client() and not cs.is_host())
	assert_true(loop.host_session.is_host())
	assert_eq(cs.local_humans(), [1] as Array[int])
	assert_eq(cs.seat(0).kind, SeatInfo.Kind.BOT)
	assert_eq(cs.seat(1).kind, SeatInfo.Kind.HUMAN)
	var out := loop.drive(self)
	assert_eq(out["refused"], 0, "no command refused")
	assert_gt(out["commands"], 5)
	_assert_same_end()
	var sizes: Array = loop.inbox[0].map(func(m: Dictionary) -> int: return var_to_bytes(m).size())
	var total: int = sizes.reduce(func(a: int, b: int) -> int: return a + b, 0)
	var z: Array = loop.inbox[0].map(func(m: Dictionary) -> int: return NetProtocol.encode(m).size())
	gut.p("on the wire (zstd): %d bytes" % z.reduce(func(a: int, b: int) -> int: return a + b, 0))
	gut.p("host → client: %d messages, %d bytes (max %d) before ENet compression" % [sizes.size(), total, sizes.max()])
	assert_lt(sizes.max(), 64 * 1024, "START stays small")


func test_garage_draft_two_clients_and_host_human() -> void:
	var seats: Array[SeatInfo] = [SeatInfo.human("Hôte", 3), _remote(), SeatInfo.bot("Max", 0), _remote()]
	_start(seats, ["Léa", "Inès"], {"enabled": true, "regular": true, "advanced": true, "quick_start": false})
	assert_eq(loop.client_sessions[0].phase(), RacePhase.DRAFT)
	assert_eq(loop.client_sessions[0].entry_route(), &"garage")
	assert_eq(loop.host_session.local_humans(), [0] as Array[int])
	var out := loop.drive(self)
	assert_eq(out["refused"], 0, "no command refused")
	_assert_same_end()


## Two humans on the host's device (« Ajouter : Humain » online): both play
## from the host's session, the client never sees their cards.
func test_two_local_humans_on_the_host_race_and_draft() -> void:
	var seats: Array[SeatInfo] = [SeatInfo.human("Hôte", 3), SeatInfo.human("Paul", 4), _remote(), SeatInfo.bot("Max", 0)]
	_start(seats, ["Léa"], {"enabled": true, "regular": true, "advanced": false, "quick_start": false})
	assert_eq(loop.host_session.local_humans(), [0, 1] as Array[int])
	assert_eq(loop.client_sessions[0].local_humans(), [2] as Array[int])
	assert_eq(loop.client_sessions[0].phase(), RacePhase.DRAFT)
	assert_eq(loop.client_sessions[0].seat(1).kind, SeatInfo.Kind.REMOTE, "the host's second human is remote for the client")
	var out := loop.drive(self)
	assert_eq(out["refused"], 0, "no command refused")
	assert_gt(out["commands"], 5)
	_assert_same_end()


func test_version_mismatch_refused() -> void:
	assert_eq(loop.host.set_seats([SeatInfo.bot("Max", 0), _remote()] as Array[SeatInfo]), "")
	var t := NetTransport.new()
	var got: Array = []
	t.message_received.connect(func(_p: int, m: Dictionary) -> void: got.append(m))
	t.peer_connected.connect(func(_p: int) -> void:
		var hello := NetProtocol.hello("Vieux", 1, NetProtocol.new_token())
		hello["v"] = NetProtocol.PROTOCOL_VERSION + 1
		t.send(NetTransport.HOST_PEER, hello))
	t.join("127.0.0.1", loop.port)
	loop.client_ts.append(t)
	assert_true(loop.pump_until(func() -> bool: return not got.is_empty()))
	assert_eq(got[0], {"t": NetProtocol.REFUSE, "reason": "version_mismatch"})
	assert_eq(loop.host.lobby.seat_of_peer(2), -1)
	loop.host.tick(1.0)  # kick after the delay
	assert_true(loop.pump_until(func() -> bool: return not t.is_open()), "dropped by the host")


func test_lobby_full_and_match_running() -> void:
	_start([SeatInfo.bot("Max", 0), _remote()] as Array[SeatInfo], ["Léa"])
	var late: NetLoop.NetClient = loop.add_client(self, "Tard", 2)
	var reason := [""]
	late.failed.connect(func(k: String) -> void: reason[0] = k)
	assert_true(loop.pump_until(func() -> bool: return reason[0] != ""))
	assert_eq(reason[0], "match_running")


func test_command_for_another_seat_refused() -> void:
	_start([SeatInfo.bot("Max", 0), _remote()] as Array[SeatInfo], ["Léa"])
	var t: NetTransport = loop.client_ts[0]
	t.send(NetTransport.HOST_PEER, MatchWire.cmd(99, 0, {"type": "plan", "gear": 1, "cards": []}))
	t.send(NetTransport.HOST_PEER, MatchWire.cmd(100, 1, {"type": "plan", "gear": 1, "cards": [], "x": 1}))
	var box: Array = loop.inbox[0]
	assert_true(loop.pump_until(func() -> bool: return box.filter(func(m: Dictionary) -> bool: return m["t"] == "refused").size() >= 2))
	var refusals := box.filter(func(m: Dictionary) -> bool: return m["t"] == "refused")
	assert_eq(refusals[0]["reason"], "not_your_seat")
	assert_eq(refusals[0]["seq"], 99)
	assert_eq(refusals[1]["reason"], "bad_args")


## No message ever carried another player's private cards nor any secret.
func _assert_no_hidden_cards(box: Array, seat: int) -> void:
	var leaks := 0
	for msg: Dictionary in box:
		if _has_key(msg, "secret") or _has_key(msg, "seed") or _has_key(msg, "token"):
			leaks += 1
		for ev: Dictionary in msg.get("events", []):
			if ev.has("private_to") and int(ev["private_to"]) != seat and ev.has("cards"):
				leaks += 1
		var sync: Dictionary = msg.get("sync", {})
		var me: Dictionary = (sync.get("snap", {}) as Dictionary).get("me", {})
		if not me.is_empty() and int(me.get("id", -1)) != seat:
			leaks += 1
	assert_eq(leaks, 0, "hidden information sent to the client")
	assert_gt(box.size(), 10)


func _has_key(v: Variant, key: String) -> bool:
	if v is Dictionary:
		for k: Variant in v:
			if str(k) == "track_doc":
				continue   # scenery items have a "seed" of their own (developer builds send built-ins)
			if str(k) == key or _has_key(v[k], key):
				return true
	elif v is Array:
		for x: Variant in v:
			if _has_key(x, key):
				return true
	return false
