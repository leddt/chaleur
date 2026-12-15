extends RefCounted
## Loopback rig for the net tests: a host (NetHost + Session) and clients
## (NetClient + Session) over real ENet on 127.0.0.1, in one process,
## polled manually.

const NetTransport := preload("res://net/net_transport.gd")
const NetHost := preload("res://net/net_host.gd")
const NetClient := preload("res://net/net_client.gd")
const NetProtocol := preload("res://net/net_protocol.gd")
const SessionFixture := preload("res://tests/unit/session/session_fixture.gd")
const ClientBackend := preload("res://session/client_backend.gd")

var port: int
var host_t := NetTransport.new()
var host: NetHost
var host_session: Node
var clients: Array = []          # NetClient
var client_sessions: Array = []  # Session nodes
var client_ts: Array = []        # NetTransport
## Every raw message each client received: index -> [msg].
var inbox: Array = []


func _init(test: GutTest, p_port: int) -> void:
	port = p_port
	host_session = SessionFixture.make_session(test)
	host_session.auto_pump = true
	host = NetHost.new(host_t, host_session)
	assert(host_t.host(port, 6) == OK)


## Adds a client (not yet connected: call pump_until).
func add_client(test: GutTest, player_name: String, color: int, token: String = "", session: Node = null) -> NetClient:
	var t := NetTransport.new()
	var s: Node = session if session != null else SessionFixture.make_session(test)
	var c := NetClient.new(t, s, player_name, color, token if token != "" else NetProtocol.new_token())
	var box: Array = []
	t.message_received.connect(func(_p: int, m: Dictionary) -> void: box.append(m))
	inbox.append(box)
	clients.append(c)
	client_sessions.append(s)
	client_ts.append(t)
	t.join("127.0.0.1", port)
	return c


## Client [param i] loses its link (its session closes, as on host_lost).
## Returns its session (reuse it to rejoin).
func drop_client(i: int) -> Node:
	var c: NetClient = clients[i]
	var t: NetTransport = client_ts[i]
	var s: Node = client_sessions[i]
	c.dispose()
	t.close()
	s.end_match()
	clients.remove_at(i)
	client_ts.remove_at(i)
	client_sessions.remove_at(i)
	inbox.remove_at(i)
	return s


func poll() -> void:
	host_t.poll()
	host.tick(0.0)
	for t: NetTransport in client_ts:
		t.poll()


## Polls until [param cond] is true (false after [param max_frames]).
func pump_until(cond: Callable, max_frames: int = 600) -> bool:
	for i in max_frames:
		poll()
		if cond.call():
			return true
		OS.delay_msec(2)
	return false


## Plays every client seat (BotDriver on the client's viewer engine) and the
## host's local humans until the race ends or [param stop] returns true.
## With [param test], each client decision is checked against the host
## engine (check, options, pending, previews). Returns counters.
func drive(test: GutTest, stop: Callable = Callable(), max_iter: int = 200000) -> Dictionary:
	var out := {"commands": 0, "refused": 0, "checks": 0}
	var busy: Array[bool] = []
	for cs: Node in client_sessions:
		busy.append(false)
		var i := busy.size() - 1
		cs.events_published.connect(func(_e: Array[Dictionary]) -> void: busy[i] = false)
		cs.command_refused.connect(func(_p: int, _r: CmdResult) -> void:
			busy[i] = false
			out["refused"] += 1)
	for n in max_iter:
		poll()
		if not host_session.is_active() or (stop.is_valid() and stop.call()):
			break
		if SessionFixture.play_humans(host_session):
			continue
		for i in client_sessions.size():
			var cs: Node = client_sessions[i]
			if busy[i] or not cs.is_active() or cs.waiting_for_local_humans().is_empty() or not quiet():
				continue
			var seat: int = cs.local_humans()[0]
			var backend: ClientBackend = cs.match_backend()
			var cmd := BotDriver.decide(backend.viewer_engine(), seat)
			if test != null:
				verify(test, cs, seat, cmd)
				out["checks"] += 1
			busy[i] = true
			var r: CmdResult = cs.submit(seat, cmd)
			if not (r.ok and r.reason == &"sent"):
				push_error("client submit failed: %s" % r.reason)
			out["commands"] += 1
	return out


## True when no message arrived during a few more polls (clients caught up).
func quiet() -> bool:
	var before := _received()
	for i in 4:
		OS.delay_msec(1)
		poll()
	return _received() == before


## The client's synchronous answers equal the host engine's.
func verify(test: GutTest, cs: Node, seat: int, cmd: Dictionary) -> void:
	var eng: RaceEngine = host_session.match_backend().engine
	test.assert_eq(cs.check(seat, cmd).ok, eng.check(seat, cmd).ok, "check %s" % cmd)
	test.assert_eq_deep(cs.options(seat), eng.options(seat))
	test.assert_eq(cs.waiting_for(), eng.pending_players())
	for p in eng.state.players.size():
		for extra in [0, 3, 7]:
			test.assert_eq_deep(cs.preview_move(p, extra), eng.preview_move(p, extra))
	if eng.state.step == RaceStep.SLIPSTREAM and eng.state.active() == seat:
		test.assert_eq_deep(cs.preview_move(seat, 0, true), eng.preview_move(seat, 0, true))


func _received() -> int:
	var n := 0
	for box: Array in inbox:
		n += box.size()
	return n


func close() -> void:
	host.dispose()
	for c: NetClient in clients:
		c.dispose()
	for t: NetTransport in client_ts:
		t.close()
		for sig: Signal in [t.peer_connected, t.peer_disconnected, t.message_received, t.connection_failed]:
			for c: Dictionary in sig.get_connections():
				sig.disconnect(c["callable"])
	host_t.close()
