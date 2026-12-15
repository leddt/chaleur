extends RefCounted
## One ENet endpoint (host = listen server, or client), used WITHOUT the
## scene tree: messages are Dictionaries sent as raw reliable packets
## (net_protocol.gd encoding), and the owner calls `poll()` every frame.
## Several transports can live in one process (the loopback tests do).

const NetProtocol := preload("res://net/net_protocol.gd")

## Host: a client connected. Client: the connection to the host is up (peer 1).
signal peer_connected(peer: int)
## Host: a client left. Client: the host is gone (peer 1).
signal peer_disconnected(peer: int)
## A decoded message (oversized or undecodable packets are dropped).
signal message_received(peer: int, msg: Dictionary)
## Client: the connection attempt failed (never connected).
signal connection_failed

const HOST_PEER := 1

var peer: ENetMultiplayerPeer
var is_server := false
## Packets dropped because oversized or malformed (per transport).
var dropped := 0
var _connected := false
## Connection events seen inside peer.poll(), emitted after it returns
## (closing an ENet peer from its own callback crashes the engine).
var _events: Array[Array] = []
## Host: connected client ids (sends to others are dropped).
var _peers: Dictionary = {}
## Host that left with close_after_sending(): the old endpoint, polled until
## its last packets are out (or LINGER_MS), then closed.
var _linger: ENetMultiplayerPeer
var _linger_until := 0
const LINGER_MS := 1000


## Listen on [param port]. Error codes from ENet (ERR_CANT_CREATE: port taken).
func host(port: int, max_clients: int) -> Error:
	close()
	var p := ENetMultiplayerPeer.new()
	var err := p.create_server(port, max_clients)
	if err != OK:
		return err
	adopt(p, true)
	return OK


## Connect to [param address]:[param port] (optionally from a fixed local
## port, as noray requires).
func join(address: String, port: int, local_port: int = 0) -> Error:
	close()
	var p := ENetMultiplayerPeer.new()
	var err := p.create_client(address, port, 0, 0, 0, local_port)
	if err != OK:
		return err
	adopt(p, false)
	return OK


## Takes over an already created peer (noray hosting).
func adopt(p: ENetMultiplayerPeer, server: bool) -> void:
	peer = p
	is_server = server
	_connected = false
	peer.peer_connected.connect(_on_peer_connected)
	peer.peer_disconnected.connect(_on_peer_disconnected)


func is_open() -> bool:
	return peer != null


## Client: connected to the host.
func is_connected_to_host() -> bool:
	return peer != null and not is_server and _connected


## Pumps ENet: connection events, then every received packet.
func poll() -> void:
	if _linger != null:
		_linger.poll()
		if Time.get_ticks_msec() >= _linger_until:
			_close_linger()
	if peer == null:
		return
	_events.clear()
	peer.poll()
	var seen := _events.duplicate()
	_events.clear()
	for e in seen:
		if e[0] == "up":
			_peers[int(e[1])] = true
			peer_connected.emit(int(e[1]))
	if peer != null and not is_server and not _connected \
			and peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		close()
		connection_failed.emit()
		return
	_drain()
	var lost := false
	for e in seen:
		if e[0] == "down":
			_peers.erase(int(e[1]))
			lost = lost or not is_server
			peer_disconnected.emit(int(e[1]))
	if lost:
		close()


func _drain() -> void:
	var limit := NetProtocol.MAX_CLIENT_PACKET if is_server else NetProtocol.MAX_HOST_PACKET
	while peer != null and peer.get_available_packet_count() > 0:
		var from := peer.get_packet_peer()
		var msg := NetProtocol.decode(peer.get_packet(), limit)
		if msg.is_empty():
			dropped += 1
			continue
		message_received.emit(from, msg)


## Sends [param msg] reliably to [param to] (client: HOST_PEER).
func send(to: int, msg: Dictionary) -> void:
	if peer == null or not _peers.has(to):
		return
	peer.set_transfer_mode(MultiplayerPeer.TRANSFER_MODE_RELIABLE)
	peer.set_target_peer(to)
	peer.put_packet(NetProtocol.encode(msg))


## Host: drops a client (pending packets are flushed first).
func kick(client: int) -> void:
	if peer != null and is_server and _peers.has(client):
		peer.disconnect_peer(client)


## Host: closes, but every client first gets the packets already sent, then
## a clean disconnect (close() would drop them): the old endpoint lingers,
## polled by poll(), for up to LINGER_MS. Hosting again closes it at once.
func close_after_sending() -> void:
	if peer == null or not is_server or _peers.is_empty():
		close()
		return
	var p := peer
	for id: int in _peers:
		var pp := p.get_peer(id)
		if pp != null:
			pp.peer_disconnect_later()
	_detach()
	_close_linger()
	_linger = p
	_linger_until = Time.get_ticks_msec() + LINGER_MS


func close() -> void:
	_close_linger()
	if peer == null:
		return
	_detach().close()


func _close_linger() -> void:
	if _linger != null:
		_linger.close()
		_linger = null


## Forgets the endpoint (signals disconnected); returns it.
func _detach() -> ENetMultiplayerPeer:
	var p := peer
	peer = null
	_connected = false
	_peers.clear()
	p.peer_connected.disconnect(_on_peer_connected)
	p.peer_disconnected.disconnect(_on_peer_disconnected)
	return p


func _on_peer_connected(id: int) -> void:
	if not is_server:
		_connected = true
	_events.append(["up", id])


func _on_peer_disconnected(id: int) -> void:
	_events.append(["down", id])
