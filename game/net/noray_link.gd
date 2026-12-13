extends RefCounted
## noray NAT punch-through / relay (netfox.noray autoloads `Noray` and
## `PacketHandshake`), ported from v1 net.gd. The host registers and shares
## the code `server:oid`; a client asks noray for a NAT connection, then a
## relay after NAT_DELAY seconds, handshakes over UDP and connects ENet from
## Noray's local port. Error keys: Txt.Net.error(key).

const NetTransport := preload("res://net/net_transport.gd")

signal status(key: String)
## Non-fatal problem while a client tries NAT / relay (key).
signal problem(key: String)

const REGISTER_TIMEOUT := 5.0
const NAT_DELAY := 3.0

var owner: Node
var transport: NetTransport
var oid := ""
var hosting := false
var _gen := 0
var _joining := false


func _init(p_owner: Node, p_transport: NetTransport) -> void:
	owner = p_owner
	transport = p_transport


## Connects to noray and registers. "" or an error key.
func bootstrap(server: String, port: int) -> String:
	stop()
	var gen := _gen
	if server.strip_edges() == "":
		return "noray_missing"
	status.emit("noray_connecting")
	var err: Error = await Noray.connect_to_host(server.strip_edges(), port)
	if err != OK or gen != _gen:
		return "noray_unreachable"
	if Noray.register_host() != OK:
		return "noray_register"
	var wait := REGISTER_TIMEOUT
	while wait > 0.0 and (Noray.oid == "" or Noray.pid == ""):
		if gen != _gen:
			return "noray_lost"
		if not Noray.is_connected_to_host():
			return "noray_lost"
		await owner.get_tree().process_frame
		wait -= owner.get_process_delta_time()
	if Noray.oid == "" or Noray.pid == "":
		return "noray_timeout"
	status.emit("noray_registering")
	err = await Noray.register_remote()
	if err != OK or gen != _gen:
		return "noray_register"
	Noray.on_connect_nat.connect(_on_nat)
	Noray.on_connect_relay.connect(_on_relay)
	return ""


## After bootstrap: listen on Noray's local port. "" or an error key.
func start_host(max_clients: int) -> String:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(Noray.local_port, max_clients) != OK:
		return "port_in_use"
	transport.adopt(peer, true)
	hosting = true
	oid = Noray.oid
	return ""


## After bootstrap: ask for a NAT punch, then a relay. The transport
## connects when a handshake succeeds.
func start_join(host_oid: String) -> String:
	oid = host_oid
	_joining = true
	if Noray.connect_nat(host_oid) != OK:
		return "noray_register"
	status.emit("nat_punch")
	var gen := _gen
	await owner.get_tree().create_timer(NAT_DELAY).timeout
	if gen == _gen and _joining and not transport.is_open():
		status.emit("relay")
		Noray.connect_relay(host_oid)
	return ""


## Hosting: still registered with the noray server (the share code works).
func registered() -> bool:
	return hosting and oid != "" and Noray.is_connected_to_host()


func stop() -> void:
	_gen += 1
	_joining = false
	hosting = false
	oid = ""
	if Noray.on_connect_nat.is_connected(_on_nat):
		Noray.on_connect_nat.disconnect(_on_nat)
	if Noray.on_connect_relay.is_connected(_on_relay):
		Noray.on_connect_relay.disconnect(_on_relay)
	Noray.disconnect_from_host()


func _on_nat(address: String, port: int) -> void:
	_on_peer(address, port, false)


func _on_relay(address: String, port: int) -> void:
	_on_peer(address, port, true)


func _on_peer(address: String, port: int, via_relay: bool) -> void:
	if hosting:
		if transport.peer != null:
			await PacketHandshake.over_enet(transport.peer.host, address, port)
		return
	if not _joining or transport.is_open():
		return
	var gen := _gen
	var udp := PacketPeerUDP.new()
	if udp.bind(Noray.local_port) != OK:
		problem.emit("bind_failed")
		return
	udp.set_dest_address(address, port)
	var hs: Error = await PacketHandshake.over_packet_peer(udp)
	udp.close()
	if gen != _gen or not _joining or transport.is_open():
		return
	if hs != OK and hs != ERR_BUSY:
		if via_relay:
			problem.emit("handshake_failed")
		return
	if transport.join(address, port, Noray.local_port) == OK:
		_joining = false
		status.emit("connected_relay" if via_relay else "connected_p2p")
