extends RefCounted
## Client role of online play: says hello (protocol version, name, colour,
## reconnect token), follows the lobby, opens the client side of the match in
## the Session (ClientBackend) and forwards match messages. No scene tree:
## the owner polls the transport. Protocol: net/README.md.

const NetProtocol := preload("res://net/net_protocol.gd")
const MatchWire := preload("res://session/match_wire.gd")
const NetTransport := preload("res://net/net_transport.gd")

## The host accepted us on [param seat].
signal welcomed(seat: int)
signal lobby_changed(view: Dictionary)
## The host refused our last identity (key: name_taken, color_taken…);
## player_name / color_index are back to our seat's in the lobby view.
signal identity_refused(key: String)
signal match_started
signal returned_to_lobby
## The host refused us (reason key: version_mismatch, lobby_full…) or the
## link failed (host_lost, connection_failed). Text: Txt.Net.error(key).
signal failed(key: String)

var transport: NetTransport
var session: Node
var player_name := ""
var color_index := 0
var token := ""
## Our seat (-1 until welcomed).
var seat := -1
## Last lobby view from the host ({} until received).
var lobby_view: Dictionary = {}
## Host messages dropped because malformed.
var rejected := 0
## The ClientBackend this client feeds (a new one on every START / rejoin).
var _backend: MatchBackend


func _init(p_transport: NetTransport, p_session: Node, p_name: String, p_color: int, p_token: String) -> void:
	transport = p_transport
	session = p_session
	player_name = p_name
	color_index = p_color
	token = p_token
	transport.peer_connected.connect(_on_connected)
	transport.peer_disconnected.connect(_on_disconnected)
	transport.connection_failed.connect(_on_connection_failed)
	transport.message_received.connect(_on_message)
	if transport.is_connected_to_host():
		_on_connected(NetTransport.HOST_PEER)


func set_ready(on: bool) -> void:
	transport.send(NetTransport.HOST_PEER, {"t": NetProtocol.READY, "on": on})


## Asks the host for a new name / colour in the lobby (host checks both).
func set_identity(p_name: String, p_color: int) -> void:
	player_name = p_name
	color_index = p_color
	transport.send(NetTransport.HOST_PEER, {"t": NetProtocol.IDENTITY, "name": p_name, "color": p_color})


## Asks the host for a full state (after a suspected desync).
func request_resync() -> void:
	transport.send(NetTransport.HOST_PEER, {"t": MatchWire.RESYNC})


## Disconnects from the transport (breaks the reference cycle). The owner
## closes the transport.
func dispose() -> void:
	for c: Dictionary in get_incoming_connections():
		var sig: Signal = c["signal"]
		if sig.get_object() == transport:
			sig.disconnect(c["callable"])


func _on_connected(peer: int) -> void:
	if peer == NetTransport.HOST_PEER:
		transport.send(peer, NetProtocol.hello(player_name, color_index, token))


## The Session still runs the match this client opened.
func _ours() -> bool:
	return _backend != null and session.is_client() and session.match_backend() == _backend


func _wire(backend: MatchBackend) -> void:
	_backend = backend
	backend.connect(&"outgoing", _send_to_host)


func _send_to_host(msg: Dictionary) -> void:
	transport.send(NetTransport.HOST_PEER, msg)


func _on_connection_failed() -> void:
	failed.emit("connection_failed")


func _on_disconnected(peer: int) -> void:
	if peer != NetTransport.HOST_PEER:
		return
	if _ours():
		session.end_match()
	failed.emit("host_lost")


func _on_message(peer: int, msg: Dictionary) -> void:
	if peer != NetTransport.HOST_PEER or NetProtocol.check_from_host(msg) != "":
		rejected += 1
		return
	match str(msg["t"]):
		NetProtocol.WELCOME:
			seat = int(msg["seat"])
			welcomed.emit(seat)
		NetProtocol.REFUSE:
			transport.close()
			failed.emit(str(msg["reason"]))
		NetProtocol.LOBBY:
			lobby_view = msg["lobby"]
			# Never trust a track document: a refused one is dropped (no preview).
			if lobby_view.has("track_doc") and TrackDocGuard.check(lobby_view["track_doc"]) != "":
				lobby_view.erase("track_doc")
				rejected += 1
			if msg.has("refused"):
				_identity_refused(str(msg["refused"]))
			lobby_changed.emit(lobby_view.duplicate(true))
		NetProtocol.TO_LOBBY:
			if _ours():
				session.end_match()
			returned_to_lobby.emit()
		MatchWire.START, MatchWire.SYNC:
			_open_match(msg)
		_:
			if _ours():
				_backend.receive(msg)


func _identity_refused(key: String) -> void:
	var seats: Array = lobby_view.get("seats", [])
	if seat >= 0 and seat < seats.size():
		player_name = str(seats[seat]["name"])
		color_index = int(seats[seat]["color_index"])
	identity_refused.emit(key)


func _open_match(msg: Dictionary) -> void:
	if int(msg["viewer"]) != seat:
		rejected += 1
		return
	if str(msg["t"]) == MatchWire.SYNC and _ours():
		_backend.receive(msg)
		return
	if session.start_client(msg, _wire):
		match_started.emit()
	else:
		failed.emit(str(session.last_error))
