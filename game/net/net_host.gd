extends RefCounted
## Host role of online play: registers peers (version handshake, seat
## claims), keeps the lobby, starts / closes matches through the Session, and
## handles dropped players. No scene tree: the owner calls `tick(delta)`
## after polling the transport. Protocol: net/README.md.

const NetProtocol := preload("res://net/net_protocol.gd")
const LobbyModel := preload("res://net/lobby_model.gd")
const MatchWire := preload("res://session/match_wire.gd")
const NetTransport := preload("res://net/net_transport.gd")
const PeerGuard := preload("res://net/peer_guard.gd")
const DropTracker := preload("res://net/drop_tracker.gd")

signal lobby_changed(view: Dictionary)
signal match_started
signal returned_to_lobby
## A remote player dropped during a match. [param timeout_s] < 0: no automatic
## bot takeover (the host decides).
signal seat_dropped(seat: int, player_name: String, timeout_s: float)
signal seat_returned(seat: int)
signal seat_taken_over(seat: int)

## Peers must say hello within this delay or are dropped.
const HELLO_TIMEOUT := 10.0
## Delay between a refusal and the disconnection (lets the reason arrive).
const KICK_DELAY := 0.5

## Seconds before a bot takes a dropped seat over (<= 0: never automatically,
## the host calls give_seat_to_bot or waits).
var drop_timeout := 30.0
## Level of the bot that takes a dropped seat over.
var takeover_level := SeatInfo.BALANCED
var lobby := LobbyModel.new()
var transport: NetTransport
## The Session node (autoload, or a test instance).
var session: Node
## Dropped seats not taken over yet (timers / waited for).
var _drops := DropTracker.new()
## Reconnect tokens of players kicked from this lobby (refused on hello).
var _banned: Array[String] = []
## Hello deadlines, delayed kicks, flood caps.
var _guard := PeerGuard.new()


func _init(p_transport: NetTransport, p_session: Node) -> void:
	transport = p_transport
	session = p_session
	transport.peer_connected.connect(_on_peer_connected)
	transport.peer_disconnected.connect(_on_peer_disconnected)
	transport.message_received.connect(_on_message)


## Timers: hello deadline, delayed kicks, automatic bot takeover. Also
## notices a match closed directly through the Session (host quit the race)
## and sends everyone back to the lobby.
func tick(delta: float) -> void:
	if lobby.in_race and not session.is_host():
		return_to_lobby()
	for peer in _guard.tick(delta):
		transport.kick(peer)
	for seat in _drops.tick(delta):
		give_seat_to_bot(seat)


# --- Host actions ----------------------------------------------------------------

## "" or a reason key ("seat_taken", "player_count", "match_running").
func set_seats(seats: Array[SeatInfo], handicaps: Array[int] = []) -> String:
	if lobby.in_race:
		return "match_running"
	var err := lobby.set_seats(seats, handicaps)
	if err == "":
		broadcast_lobby()
	return err


func set_race(track_id: String, laps: int, garage: Dictionary) -> void:
	lobby.track_id = track_id
	lobby.laps = maxi(0, laps)
	lobby.garage = garage.duplicate()
	broadcast_lobby()


## Starts the match (new random seed, hidden). "" or a reason key
## ("seats_open", "not_ready", "match_running", Session.last_error keys).
func start_match(seed_value: int = -1) -> String:
	if lobby.in_race:
		return "match_running"
	var err := lobby.can_start()
	if err != "":
		return err
	var cfg := RaceConfig.make([], lobby.laps, seed_value if seed_value >= 0 else randi())
	cfg.garage = lobby.garage.duplicate()
	for h in lobby.handicaps():
		cfg.players.append({"name": "", "handicap": h})
	var wire := func(backend: MatchBackend) -> void:
		backend.connect(&"outgoing", _send)
	if not session.start_host(cfg, lobby.track_id, lobby.seat_infos(), lobby.seat_peers(), wire):
		return str(session.last_error)
	lobby.in_race = true
	_drops.clear()
	broadcast_lobby()
	match_started.emit()
	return ""


## Same lobby, new race (after the results): connected players stay ready.
## "" or a reason key; when the new race cannot start (a player left),
## everyone is sent back to the lobby instead.
func rematch() -> String:
	if not lobby.in_race:
		return start_match()
	_close_match(true)
	var err := start_match()
	if err != "":
		_send_to_lobby()
	return err


## Closes the match; every client goes back to the lobby.
func return_to_lobby() -> void:
	_close_match()
	_send_to_lobby()


## Lobby only: removes the player of remote seat [param seat] (refusal
## "kicked", ignored meanwhile, dropped KICK_DELAY later). Their token is
## refused for the rest of this lobby. False if nobody holds the seat.
func kick(seat: int) -> bool:
	var peer := lobby.peer_of_seat(seat)
	if lobby.in_race or peer == 0:
		return false
	_banned.append(str(lobby.slots[seat]["token"]))
	transport.send(peer, {"t": NetProtocol.REFUSE, "reason": "kicked"})
	lobby.release(peer)
	_guard.kick_later(peer, KICK_DELAY)
	broadcast_lobby()
	return true


## The host leaves: tells every client (refusal "host_left"); the owner
## then closes with transport.close_after_sending().
func say_goodbye() -> void:
	for peer in lobby.peers():
		transport.send(peer, {"t": NetProtocol.REFUSE, "reason": "host_left"})


## A bot takes the dropped seat [param seat] over (the player may still come
## back with the same token and get it back).
func give_seat_to_bot(seat: int, level: int = -1) -> bool:
	_drops.forget(seat)
	if not session.take_over_seat(seat, takeover_level if level < 0 else level):
		return false
	seat_taken_over.emit(seat)
	return true


## Cancels the automatic takeover of [param seat] (wait for the player).
## The seat stays dropped and the host may still call give_seat_to_bot.
func keep_waiting(seat: int) -> void:
	_drops.wait(seat)


## Seats waiting for their player (dropped, not taken over), with or
## without a takeover timer.
func dropped_seats() -> Array[int]:
	return _drops.seats()


func broadcast_lobby() -> void:
	var msg := {"t": NetProtocol.LOBBY, "lobby": lobby.public_view()}
	for peer in lobby.peers():
		transport.send(peer, msg)
	lobby_changed.emit(lobby.public_view())


## Disconnects from the transport (breaks the reference cycle). The owner
## closes the transport.
func dispose() -> void:
	for c: Dictionary in get_incoming_connections():
		var sig: Signal = c["signal"]
		if sig.get_object() == transport:
			sig.disconnect(c["callable"])


# --- Transport events ------------------------------------------------------------

func _send(peer: int, msg: Dictionary) -> void:
	transport.send(peer, msg)


func _close_match(keep_ready: bool = false) -> void:
	lobby.end_race(keep_ready)
	_drops.clear()
	if session.is_host():
		session.end_match()


func _on_peer_connected(peer: int) -> void:
	_guard.greet(peer, HELLO_TIMEOUT)


func _send_to_lobby() -> void:
	for peer in lobby.peers():
		transport.send(peer, {"t": NetProtocol.TO_LOBBY})
	broadcast_lobby()
	returned_to_lobby.emit()


func _on_peer_disconnected(peer: int) -> void:
	_guard.forget(peer)
	var seat := lobby.release(peer)
	if seat < 0:
		return
	if lobby.in_race and session.is_host():
		session.unbind_remote_seat(seat)
		if session.is_active() and session.seat(seat).is_remote():
			_drops.add(seat, drop_timeout)
			seat_dropped.emit(seat, session.seat(seat).name, drop_timeout if drop_timeout > 0.0 else -1.0)
	broadcast_lobby()


func _on_message(peer: int, msg: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	if _guard.is_kicked(peer) or not _guard.allow(peer, now):
		return
	var seat := lobby.seat_of_peer(peer)
	if seat < 0:
		_on_hello(peer, msg)
		return
	if NetProtocol.check_from_client(msg) != "":
		return
	match str(msg["t"]):
		NetProtocol.READY:
			if not lobby.in_race and lobby.set_ready(peer, bool(msg["on"])):
				broadcast_lobby()
		MatchWire.RESYNC:
			if session.is_host() and _guard.allow_resync(peer, now):
				session.match_backend().receive(peer, msg)
		MatchWire.CMD:
			if session.is_host():
				session.match_backend().receive(peer, msg)


func _on_hello(peer: int, msg: Dictionary) -> void:
	var err := NetProtocol.check_hello(msg)
	if err == "" and str(msg["token"]) in _banned:
		err = "kicked"
	var claim := {}
	if err == "":
		claim = lobby.claim(peer, str(msg["name"]), int(msg["color"]), str(msg["token"]))
		err = str(claim["error"])
	if err != "":
		transport.send(peer, {"t": NetProtocol.REFUSE, "reason": err})
		_guard.kick_later(peer, KICK_DELAY)
		return
	_guard.greeted(peer)
	var seat := int(claim["seat"])
	var previous := int(claim["previous"])
	if previous != 0 and previous != peer:
		transport.kick(previous)
	transport.send(peer, {"t": NetProtocol.WELCOME, "v": NetProtocol.PROTOCOL_VERSION, "seat": seat})
	broadcast_lobby()
	if lobby.in_race and session.is_host():
		_drops.forget(seat)
		session.restore_remote_seat(seat, peer)
		seat_returned.emit(seat)
