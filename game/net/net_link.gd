extends Node
## Connection side of the Net autoload (net.gd extends it): signals, state,
## host / join / leave over ENet (direct IP + UPnP) or noray, roles.
## Lobby and share-hint API: net.gd. Documentation: net/README.md.

const NetTransport := preload("res://net/net_transport.gd")
const NetProtocol := preload("res://net/net_protocol.gd")
const NetHost := preload("res://net/net_host.gd")
const NetClient := preload("res://net/net_client.gd")
const NorayLink := preload("res://net/noray_link.gd")
const UpnpMapper := preload("res://net/upnp_mapper.gd")
const IpHints := preload("res://net/ip_hints.gd")
const PublicIpLookup := preload("res://net/public_ip_lookup.gd")
const RejoinMemory := preload("res://net/rejoin_memory.gd")

## Connection status key changed (Txt.Net.status(key)).
signal status_changed(key: String)
## Something failed (Txt.Net.error(key)). Fatal keys (refusals, host_lost,
## timeouts, noray_*) have already closed the link; bind_failed and
## handshake_failed are warnings while a noray join keeps trying.
signal failed(key: String)
## Lobby view (lobby_model.gd public_view shape) changed.
signal lobby_changed(view: Dictionary)
## Client: the host accepted us on [param seat].
signal welcomed(seat: int)
## The match opened in Session: Router.go(Session.entry_route()).
signal match_started
## The host closed the match: back to the lobby screen.
signal returned_to_lobby
## Host: a remote player dropped mid-race ([param timeout_s] < 0: no automatic takeover).
signal seat_dropped(seat: int, player_name: String, timeout_s: float)
signal seat_returned(seat: int)
signal seat_taken_over(seat: int)
## Share hints changed (public IP, UPnP, code): read hints().
signal hints_changed
## leave() ran (online play stopped).
signal left

enum Role { NONE, HOST, CLIENT }

const DEFAULT_PORT := 7777
const DEFAULT_NORAY_PORT := 8890
## ENet connections at most (6 cars; spare slots let the host deliver a
## "lobby_full" refusal instead of a silent connection failure).
const MAX_CLIENTS := 8
const CONNECT_TIMEOUT := 15.0
const NORAY_CONNECT_TIMEOUT := 30.0

var role := Role.NONE
## Connection status key (Txt.Net.status).
var status := ""
## Name and colour sent in the hello (client) / default host seat.
var player_name := ""
var color_index := 0
## Reconnect token of this app run: rejoining with it gets the seat back
## (after a crash, the next run reuses it: rejoin_memory.gd).
var token := NetProtocol.new_token()
## Seconds before a bot takes a dropped seat over (<= 0: the host decides).
var drop_timeout := 30.0
var port := DEFAULT_PORT
var noray_server := ""
## Look up the public IP and try UPnP when hosting directly (tests: false).
var lookup_hints := true
## The Session this node drives (the autoload; tests inject their own).
var session: Node
var public_ip := ""
var lan_ips := PackedStringArray()

var transport := NetTransport.new()
var host_role: NetHost
var client_role: NetClient
var _noray: NorayLink
var _upnp := UpnpMapper.new()
var _http: PublicIpLookup
var _gen := 0
var _last_failure := ""
## Client: what we joined ("ip:port" or share code), for rejoin_memory.gd.
var _join_target := ""


func _ready() -> void:
	if session == null:
		session = get_node_or_null(^"/root/Session")
	_noray = NorayLink.new(self, transport)
	_noray.status.connect(_set_status)
	_noray.problem.connect(func(key: String) -> void: failed.emit(key))
	_upnp.finished.connect(func(_k: String, _ip: String) -> void: hints_changed.emit())
	_http = PublicIpLookup.new()
	add_child(_http)
	_http.found.connect(_on_public_ip)


func _process(delta: float) -> void:
	transport.poll()
	if host_role != null:
		host_role.tick(delta)
	_upnp.reap()


func _exit_tree() -> void:
	if is_online():
		leave()
	transport.close()
	_upnp.shutdown()


func is_host() -> bool:
	return role == Role.HOST


func is_client() -> bool:
	return role == Role.CLIENT


func is_online() -> bool:
	return role != Role.NONE


# --- Host / join -----------------------------------------------------------------

## Hosts on UDP [param p_port] (direct IP + UPnP attempt in the background).
## OK, or an error after failed("port_in_use").
func host(p_port: int = DEFAULT_PORT) -> Error:
	leave()
	var err := transport.host(p_port, MAX_CLIENTS)
	if err != OK:
		failed.emit("port_in_use")
		return err
	port = p_port
	_become_host("hosting")
	lan_ips = IpHints.lan_ips()
	if lookup_hints:
		_http.start()
		_upnp.start(p_port)
	hints_changed.emit()
	return OK


## Hosts through noray (await it). Then share share_code() with friends.
func host_noray(server: String, server_port: int = DEFAULT_NORAY_PORT) -> Error:
	leave()
	var gen := _gen
	noray_server = server.strip_edges()
	var key: String = await _noray.bootstrap(noray_server, server_port)
	if key == "" and gen == _gen:
		key = _noray.start_host(MAX_CLIENTS)
	if gen != _gen:
		return ERR_BUSY
	if key != "":
		_fail(key)
		return FAILED
	port = Noray.local_port
	_become_host("hosting_noray")
	hints_changed.emit()
	return OK


## Joins a direct host (await it): OK once welcomed into the lobby, else an
## error (failed(key) already emitted).
func join(address: String, p_port: int = DEFAULT_PORT) -> Error:
	leave()
	if not IpHints.address_ok(address, p_port):
		failed.emit("address_invalid")
		return ERR_INVALID_PARAMETER
	if transport.join(address.strip_edges(), p_port) != OK:
		failed.emit("connection_failed")
		return ERR_CANT_CONNECT
	port = p_port
	_join_target = "%s:%d" % [address.strip_edges(), p_port]
	token = RejoinMemory.token_for(_join_target, token)
	_become_client("connecting")
	return await _await_welcome(_gen, CONNECT_TIMEOUT)


## Joins through noray with a share code `server:oid` (await it).
func join_noray(code: String, server_port: int = DEFAULT_NORAY_PORT) -> Error:
	leave()
	var parsed := IpHints.parse_share_code(code)
	if parsed.is_empty():
		failed.emit("share_code_invalid")
		return ERR_INVALID_PARAMETER
	var gen := _gen
	noray_server = str(parsed["host"])
	_join_target = code.strip_edges()
	token = RejoinMemory.token_for(_join_target, token)
	_become_client("noray_connecting")
	var key: String = await _noray.bootstrap(noray_server, server_port)
	if gen != _gen:
		return ERR_BUSY
	if key == "":
		key = await _noray.start_join(str(parsed["oid"]))
	if gen != _gen:
		return ERR_BUSY
	if key != "":
		_fail(key)
		return FAILED
	return await _await_welcome(gen, NORAY_CONNECT_TIMEOUT)


## Stops online play: closes the match (if online), the link, UPnP, noray.
func leave() -> void:
	_gen += 1
	var was := role
	if host_role != null:
		host_role.say_goodbye()
	if is_instance_valid(session) and session.is_online():
		session.end_match()
	RejoinMemory.forget()
	if host_role != null:
		host_role.dispose()
	if client_role != null:
		client_role.dispose()
	host_role = null
	client_role = null
	if was == Role.HOST:
		transport.close_after_sending()
	else:
		transport.close()
	_noray.stop()
	_upnp.release()
	_http.cancel_request()
	public_ip = ""
	role = Role.NONE
	_set_status("")
	if was != Role.NONE:
		left.emit()


# --- Internals -------------------------------------------------------------------------

func _become_host(status_key: String) -> void:
	role = Role.HOST
	host_role = NetHost.new(transport, session)
	host_role.drop_timeout = drop_timeout
	if player_name != "":
		host_role.set_seats([SeatInfo.human(player_name, color_index), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE)] as Array[SeatInfo])
	host_role.lobby_changed.connect(lobby_changed.emit)
	host_role.match_started.connect(match_started.emit)
	host_role.returned_to_lobby.connect(returned_to_lobby.emit)
	host_role.seat_dropped.connect(seat_dropped.emit)
	host_role.seat_returned.connect(seat_returned.emit)
	host_role.seat_taken_over.connect(seat_taken_over.emit)
	_set_status(status_key)


func _become_client(status_key: String) -> void:
	role = Role.CLIENT
	_last_failure = ""
	client_role = NetClient.new(transport, session, player_name, color_index, token)
	client_role.welcomed.connect(_on_welcomed)
	client_role.lobby_changed.connect(lobby_changed.emit)
	client_role.match_started.connect(match_started.emit)
	client_role.returned_to_lobby.connect(returned_to_lobby.emit)
	client_role.failed.connect(_fail)
	_set_status(status_key)


func _on_welcomed(seat: int) -> void:
	if status in ["connecting", "nat_punch", "relay", "noray_connecting", "noray_registering"]:
		_set_status("connected")
	welcomed.emit(seat)


## Waits for the welcome (or a failure / leave / timeout); then remembers
## the token for the join target.
func _await_welcome(gen: int, timeout_s: float) -> Error:
	var wait := timeout_s
	while wait > 0.0 and gen == _gen and client_role != null and client_role.seat < 0:
		await get_tree().process_frame
		wait -= get_process_delta_time()
	if gen != _gen:
		return FAILED if _last_failure != "" else ERR_BUSY
	if client_role == null or client_role.seat < 0:
		_fail("connect_timeout")
		return ERR_TIMEOUT
	RejoinMemory.remember(_join_target, token)
	return OK


## A failure that ends online play.
func _fail(key: String) -> void:
	leave()
	_last_failure = key
	failed.emit(key)


func _set_status(key: String) -> void:
	if key != status:
		status = key
		status_changed.emit(key)


func _on_public_ip(ip: String) -> void:
	if is_host():
		public_ip = ip
		hints_changed.emit()
