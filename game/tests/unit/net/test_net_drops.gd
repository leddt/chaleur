extends GutTest
## Disconnects during an online race: dropped remote seat (bot takeover by
## timeout or by the host), rejoin with the same token (seat back), host lost.

const NetLoop := preload("res://tests/unit/net/net_loop.gd")
const MatchWire := preload("res://session/match_wire.gd")

var loop: NetLoop
var dropped: Array = []
var returned: Array[int] = []
var taken: Array[int] = []


func before_each() -> void:
	loop = NetLoop.new(self, 47600 + randi() % 1500)
	dropped = []
	returned = []
	taken = []
	loop.host.seat_dropped.connect(func(s: int, n: String, t: float) -> void: dropped.append([s, n, t]))
	loop.host.seat_returned.connect(func(s: int) -> void: returned.append(s))
	loop.host.seat_taken_over.connect(func(s: int) -> void: taken.append(s))


func after_each() -> void:
	loop.close()


## Bot + 2 remote seats (Léa on 1, Inès on 2), race started and played until round 2.
func _start_and_play() -> void:
	var remote := SeatInfo.make("", 0, SeatInfo.Kind.REMOTE)
	assert_eq(loop.host.set_seats([SeatInfo.bot("Max", 0), remote, remote.duplicate_seat()] as Array[SeatInfo]), "")
	loop.host.set_race("limoilou", 1, {"enabled": false})
	for n: String in ["Léa", "Inès"]:
		var c: NetLoop.NetClient = loop.add_client(self, n, 1)
		assert_true(loop.pump_until(func() -> bool: return c.seat >= 0))
		c.set_ready(true)
	assert_true(loop.pump_until(func() -> bool: return loop.host.lobby.can_start() == ""))
	assert_eq(loop.host.start_match(9), "")
	assert_true(loop.pump_until(func() -> bool: return loop.client_sessions[1].has_match()))
	loop.drive(null, func() -> bool: return int(loop.host_session.public_snapshot().get("round", 0)) >= 2)
	assert_true(loop.host_session.is_active())


func _finish_and_compare() -> void:
	var out := loop.drive(null)
	assert_eq(out["refused"], 0)
	assert_true(loop.host_session.is_finished())
	for cs: Node in loop.client_sessions:
		assert_true(loop.pump_until(func() -> bool: return cs.is_finished()))
		assert_eq_deep(cs.public_snapshot(), loop.host_session.public_snapshot())
		assert_eq(cs.stats(), loop.host_session.stats(), "stats (also after a rejoin)")


func test_drop_then_bot_takes_over_after_timeout() -> void:
	loop.host.drop_timeout = 5.0
	_start_and_play()
	loop.drop_client(0)
	assert_true(loop.pump_until(func() -> bool: return not dropped.is_empty()), "host told")
	assert_eq(dropped[0], [1, "Léa", 5.0])
	assert_eq(loop.host.dropped_seats(), [1] as Array[int])
	loop.host.tick(2.0)
	assert_true(taken.is_empty())
	loop.host.tick(3.5)
	assert_eq(taken, [1] as Array[int])
	assert_true(loop.host_session.seat(1).is_bot())
	var other: Node = loop.client_sessions[0]
	assert_true(loop.pump_until(func() -> bool: return other.seat(1).is_bot()), "other client told")
	_finish_and_compare()


func test_rejoin_with_same_token_gets_seat_back() -> void:
	loop.host.drop_timeout = 0.0  # host decides
	_start_and_play()
	var token: String = loop.clients[0].token
	var s: Node = loop.drop_client(0)
	assert_true(loop.pump_until(func() -> bool: return not dropped.is_empty()))
	assert_eq(dropped[0][2], -1.0, "no automatic takeover")
	loop.host.tick(100.0)
	assert_true(taken.is_empty())
	var back: NetLoop.NetClient = loop.add_client(self, "Léa", 4, token, s)
	assert_true(loop.pump_until(func() -> bool: return s.has_match()), "rejoined")
	assert_eq(back.seat, 1)
	assert_eq(returned, [1] as Array[int])
	assert_eq(s.local_humans(), [1] as Array[int])
	assert_true(loop.inbox[1].any(func(m: Dictionary) -> bool: return m["t"] == MatchWire.SYNC))
	_finish_and_compare()


func test_rejoin_after_bot_takeover() -> void:
	_start_and_play()
	var token: String = loop.clients[1].token
	var s: Node = loop.drop_client(1)
	assert_true(loop.pump_until(func() -> bool: return not dropped.is_empty()))
	assert_true(loop.host.give_seat_to_bot(2))
	loop.drive(null, func() -> bool: return int(loop.host_session.public_snapshot().get("round", 0)) >= 3)
	var back: NetLoop.NetClient = loop.add_client(self, "Inès", 2, token, s)
	assert_true(loop.pump_until(func() -> bool: return s.has_match()))
	assert_eq(back.seat, 2)
	assert_true(loop.host_session.seat(2).is_remote(), "seat back to its player")
	_finish_and_compare()


func test_unknown_token_refused_during_match() -> void:
	_start_and_play()
	loop.drop_client(0)
	assert_true(loop.pump_until(func() -> bool: return not dropped.is_empty()))
	var stranger: NetLoop.NetClient = loop.add_client(self, "Intrus", 3)
	var why := [""]
	stranger.failed.connect(func(k: String) -> void: why[0] = k)
	assert_true(loop.pump_until(func() -> bool: return why[0] != ""))
	assert_eq(why[0], "match_running")


func test_host_lost_closes_client_match() -> void:
	_start_and_play()
	var why := [""]
	loop.clients[0].failed.connect(func(k: String) -> void: why[0] = k)
	loop.host_t.close()
	var cs: Node = loop.client_sessions[0]
	assert_true(loop.pump_until(func() -> bool: return why[0] != ""), "client notices")
	assert_eq(why[0], "host_lost")
	assert_false(cs.has_match())


func test_return_to_lobby_and_rematch() -> void:
	_start_and_play()
	loop.host.return_to_lobby()
	var cs: Node = loop.client_sessions[0]
	assert_true(loop.pump_until(func() -> bool: return not cs.has_match()), "client back in the lobby")
	assert_false(loop.host_session.has_match())
	assert_eq(loop.host.start_match(), "not_ready", "players confirm again")
	for c: NetLoop.NetClient in loop.clients:
		c.set_ready(true)
	assert_true(loop.pump_until(func() -> bool: return loop.host.lobby.can_start() == ""))
	assert_eq(loop.host.rematch(), "")
	assert_true(loop.pump_until(func() -> bool: return cs.has_match()))
	assert_eq(loop.clients[0].seat, 1, "same seats")
	_finish_and_compare()
