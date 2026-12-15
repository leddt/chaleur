extends GutTest
## Review fixes of online play (wave 3): rematch from the results, kicks
## (ignored at once, token refused afterwards), READY / RESYNC throttling,
## dropped seats the host waits for and hands over later, the host's
## goodbye, strict token check.

const NetLoop := preload("res://tests/unit/net/net_loop.gd")
const NetProtocol := preload("res://net/net_protocol.gd")
const PeerGuard := preload("res://net/peer_guard.gd")
const MatchWire := preload("res://session/match_wire.gd")

var loop: NetLoop


func before_each() -> void:
	loop = NetLoop.new(self, 45200 + randi() % 1200)


func after_each() -> void:
	loop.close()


## Bot + [param remotes] remote seats, everyone joined (and ready).
func _lobby(remotes: int, all_ready: bool = true) -> void:
	var seats: Array[SeatInfo] = [SeatInfo.bot("Max", 0)]
	for i in remotes:
		seats.append(SeatInfo.make("", 0, SeatInfo.Kind.REMOTE))
	assert_eq(loop.host.set_seats(seats), "")
	loop.host.set_race("limoilou", 1, {"enabled": false})
	for i in remotes:
		var c: NetLoop.NetClient = loop.add_client(self, "Joueur %d" % i, i + 1)
		assert_true(loop.pump_until(func() -> bool: return c.seat >= 0))
		if all_ready:
			c.set_ready(true)
	if all_ready:
		assert_true(loop.pump_until(func() -> bool: return loop.host.lobby.can_start() == ""))


func _finish_race() -> void:
	assert_eq(loop.host.start_match(5), "")
	for cs: Node in loop.client_sessions:
		assert_true(loop.pump_until(func() -> bool: return cs.has_match()))
	loop.drive(null)
	assert_true(loop.host_session.is_finished())


func test_rematch_keeps_connected_players_ready() -> void:
	_lobby(2)
	_finish_race()
	var olds: Array = loop.client_sessions.map(func(cs: Node) -> Object: return cs.match_backend())
	assert_eq(loop.host.rematch(), "")
	for i in loop.client_sessions.size():
		var cs: Node = loop.client_sessions[i]
		assert_true(loop.pump_until(func() -> bool: return cs.match_backend() != olds[i] and cs.is_active()))


func test_rematch_with_a_player_gone_sends_everyone_to_the_lobby() -> void:
	_lobby(2)
	_finish_race()
	loop.drop_client(0)
	assert_true(loop.pump_until(func() -> bool: return loop.host.lobby.seat_peers().size() == 1))
	var back := [false]
	loop.host.returned_to_lobby.connect(func() -> void: back[0] = true)
	assert_eq(loop.host.rematch(), "seats_open")
	assert_true(back[0], "host screens follow to the lobby")
	assert_false(loop.host_session.has_match())
	var cs: Node = loop.client_sessions[0]
	assert_true(loop.pump_until(func() -> bool: return not cs.has_match()), "client not stranded")
	assert_true(loop.inbox[0].any(func(m: Dictionary) -> bool: return m["t"] == NetProtocol.TO_LOBBY))


func test_kick_ignores_the_player_and_refuses_their_token() -> void:
	_lobby(1, false)
	var c: NetLoop.NetClient = loop.clients[0]
	var why := [""]
	c.failed.connect(func(k: String) -> void: why[0] = k)
	assert_true(loop.host.kick(1))
	assert_true(loop.host.lobby.public_view()["seats"][1]["open"], "seat open at once")
	c.set_ready(true)  # still connected for KICK_DELAY: ignored
	assert_true(loop.pump_until(func() -> bool: return why[0] != ""))
	assert_eq(why[0], "kicked")
	assert_false(loop.host.lobby.slots[1]["ready"])
	var again: NetLoop.NetClient = loop.add_client(self, "Revenant", 2, c.token)
	var why2 := [""]
	again.failed.connect(func(k: String) -> void: why2[0] = k)
	assert_true(loop.pump_until(func() -> bool: return why2[0] != ""))
	assert_eq(why2[0], "kicked", "same token refused in this lobby")
	var other: NetLoop.NetClient = loop.add_client(self, "Nouveau", 3)
	assert_true(loop.pump_until(func() -> bool: return other.seat == 1), "the seat is free for others")
	assert_false(loop.host.kick(0), "nobody holds the bot seat")


func test_ready_without_change_is_not_broadcast() -> void:
	_lobby(1, false)
	var c: NetLoop.NetClient = loop.clients[0]
	var count := [0]
	loop.host.lobby_changed.connect(func(_v: Dictionary) -> void: count[0] += 1)
	c.set_ready(true)
	assert_true(loop.pump_until(func() -> bool: return count[0] == 1))
	for i in 5:
		c.set_ready(true)
	loop.pump_until(func() -> bool: return false, 30)
	assert_eq(count[0], 1, "repeated READY: no new broadcast")


func test_resync_is_throttled_per_peer() -> void:
	_lobby(1)
	assert_eq(loop.host.start_match(5), "")
	assert_true(loop.pump_until(func() -> bool: return loop.client_sessions[0].has_match()))
	for i in 6:
		loop.clients[0].request_resync()
	loop.pump_until(func() -> bool: return false, 60)
	var syncs: Array = loop.inbox[0].filter(func(m: Dictionary) -> bool: return m["t"] == MatchWire.SYNC)
	assert_eq(syncs.size(), 1, "one full SYNC for six requests")


func test_peer_guard_limits() -> void:
	var g := PeerGuard.new()
	for i in PeerGuard.MAX_PER_SECOND:
		assert_true(g.allow(7, 1000))
	assert_false(g.allow(7, 1500), "flood")
	assert_true(g.is_kicked(7))
	assert_eq(g.tick(0.0), [7] as Array[int], "dropped on the next tick")
	assert_true(g.allow_resync(3, 0))
	assert_false(g.allow_resync(3, PeerGuard.RESYNC_INTERVAL_MS - 1))
	assert_true(g.allow_resync(3, PeerGuard.RESYNC_INTERVAL_MS))


func test_waited_seat_can_still_go_to_a_computer() -> void:
	loop.host.drop_timeout = 5.0
	_lobby(2)
	assert_eq(loop.host.start_match(5), "")
	assert_true(loop.pump_until(func() -> bool: return loop.client_sessions[1].has_match()))
	loop.drop_client(0)
	assert_true(loop.pump_until(func() -> bool: return loop.host.dropped_seats() == ([1] as Array[int])))
	loop.host.keep_waiting(1)
	loop.host.tick(100.0)
	assert_true(loop.host_session.seat(1).is_remote(), "no automatic takeover after Attendre")
	assert_eq(loop.host.dropped_seats(), [1] as Array[int], "still offered to the host")
	assert_true(loop.host.give_seat_to_bot(1))
	assert_true(loop.host_session.seat(1).is_bot())
	assert_eq(loop.host.dropped_seats(), [] as Array[int])
	var view: Dictionary = loop.clients[0].lobby_view
	assert_false(view["seats"][1]["connected"], "clients see who is disconnected")


func test_no_timer_seat_is_listed() -> void:
	loop.host.drop_timeout = 0.0
	_lobby(1)
	assert_eq(loop.host.start_match(5), "")
	assert_true(loop.pump_until(func() -> bool: return loop.client_sessions[0].has_match()))
	loop.drop_client(0)
	assert_true(loop.pump_until(func() -> bool: return loop.host.dropped_seats() == ([1] as Array[int])))


func test_host_goodbye_arrives_before_the_link_drops() -> void:
	_lobby(1)
	var why := [""]
	loop.clients[0].failed.connect(func(k: String) -> void: why[0] = k)
	loop.host.say_goodbye()
	loop.host_t.close_after_sending()
	assert_true(loop.pump_until(func() -> bool: return why[0] != ""))
	assert_eq(why[0], "host_left")


func test_token_must_be_lowercase_hex() -> void:
	var good := NetProtocol.hello("Léa", 1, NetProtocol.new_token())
	assert_eq(NetProtocol.check_hello(good), "")
	for bad: String in ["+" + "a".repeat(31), "-" + "1".repeat(31), "0x" + "f".repeat(30), "A".repeat(32)]:
		var msg := NetProtocol.hello("Léa", 1, bad)
		assert_eq(NetProtocol.check_hello(msg), "bad_hello", bad)
