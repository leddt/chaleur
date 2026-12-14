extends "res://net/net_link.gd"
## Online play (autoload `Net`, DESIGN §8). Transport (ENet listen server,
## direct IP + UPnP, or noray NAT punch / relay with the share code
## `server:oid`), the lobby protocol and the online Session backends.
## Screens use this node for the lobby and `Session` for the match itself.
## Connection (host / join / leave, signals): net_link.gd.
## API, wire format and security checks: net/README.md. Text: Txt.Net.


## Client: the host refused our last set_identity (Txt.Net.error key:
## name_taken, color_taken…); player_name / color_index are back to the
## lobby's values.
signal identity_refused(key: String)

## What the player last typed to join (prefills the lobby, "Rejoindre").
var last_join := ""
var _heartbeat := 0.0
## lobby_track() cache: hash of [track_id, track_doc] -> model.
var _lobby_track_key := 0
var _lobby_track: TrackModel


## Client: heartbeat of the rejoin record (rejoin_memory.gd).
## Host through noray: the relay registration is gone (new players can no
## longer join with the code): the code is withdrawn and failed("noray_lost")
## warns the lobby (the link and the match stay up).
func _process(delta: float) -> void:
	super(delta)
	if is_client() and client_role.seat >= 0:
		_heartbeat -= delta
		if _heartbeat <= 0.0:
			_heartbeat = RejoinMemory.HEARTBEAT_S
			RejoinMemory.remember(_join_target, token)
	if is_host() and _noray.hosting and _noray.oid != "" and not _noray.registered():
		_noray.oid = ""
		_set_status("hosting_noray_lost")
		hints_changed.emit()
		failed.emit("noray_lost")


# --- Lobby ---------------------------------------------------------------------------

## Public lobby view ({} when offline).
func lobby() -> Dictionary:
	if host_role != null:
		return host_role.lobby.public_view()
	return client_role.lobby_view.duplicate(true) if client_role != null else {}


## The lobby's track as a model (preview), null if offline / unknown / refused.
## Host: its own library file. Client: the lobby's `track_doc` when sent
## (player track, or a developer host's built-in; checked by TrackDocGuard,
## cached while the document is unchanged), else the built-in loaded locally.
func lobby_track() -> TrackModel:
	if host_role != null:
		var own := str(host_role.lobby.track_id)
		return TrackLibrary.load(own) if own != "" else null
	if client_role == null:
		return null
	var view: Dictionary = client_role.lobby_view
	var track_id := str(view.get("track_id", ""))
	var doc: Variant = view.get("track_doc")
	if doc == null:
		return TrackLibrary.load(track_id) if TrackLibrary.is_builtin_id(track_id) else null
	var key := hash([track_id, doc])
	if key != _lobby_track_key:
		_lobby_track_key = key
		_lobby_track = TrackLibrary.from_remote(doc, track_id)
	return _lobby_track


## Client: our seat (-1 before the welcome, and on the host).
func my_seat() -> int:
	return client_role.seat if client_role != null else -1


## Host: seats of the next match (REMOTE seats are open for players).
## "" or an error key (Txt.Net.error).
func set_seats(seats: Array[SeatInfo], handicaps: Array[int] = []) -> String:
	return host_role.set_seats(seats, handicaps) if host_role != null else "not_host"


## Host: track, laps (0 = track default) and Garage options. "" or an
## error key ("track": unknown track, the previous one is kept; "not_host").
func set_race(track_id: String, laps: int, garage: Dictionary) -> String:
	return host_role.set_race(track_id, laps, garage) if host_role != null else "not_host"


## Host: starts the match (random hidden seed). "" or an error key.
func start_match() -> String:
	return host_role.start_match() if host_role != null else "not_host"


## Host: new race with the same lobby (results screen "Rejouer").
func rematch() -> String:
	return host_role.rematch() if host_role != null else "not_host"


## Host: closes the match, everyone back to the lobby.
func return_to_lobby() -> void:
	if host_role != null:
		host_role.return_to_lobby()


## Host: a bot takes the dropped seat over now.
func give_seat_to_bot(seat: int, level: int = -1) -> bool:
	return host_role.give_seat_to_bot(seat, level) if host_role != null else false


## Host: no automatic takeover for this dropped seat (wait for the player).
func keep_waiting(seat: int) -> void:
	if host_role != null:
		host_role.keep_waiting(seat)


## Host, lobby only: removes the player of seat [param seat] (they cannot
## come back to this lobby). False if nobody holds it.
func kick(seat: int) -> bool:
	return host_role.kick(seat) if host_role != null else false


## Host: dropped seats not taken over by a computer (the race may wait on
## them): each can still go to a computer with give_seat_to_bot.
func dropped_seats() -> Array[int]:
	return host_role.dropped_seats() if host_role != null else [] as Array[int]


## Host and clients: seats whose remote player is disconnected (lobby view).
func offline_seats() -> Array[int]:
	var out: Array[int] = []
	var seats: Array = lobby().get("seats", [])
	for i in seats.size():
		var s: Dictionary = seats[i]
		if str(s.get("kind", "")) == "remote" and not bool(s.get("open", false)) and not bool(s.get("connected", true)):
			out.append(i)
	return out


## Client, lobby only: our new name / colour (also used by a later rejoin).
## The host refuses a colour another car has or a name another driver has
## (identity_refused; the lobby view keeps the old ones). "" or
## "name_empty" / "not_client".
func set_identity(p_name: String, p_color: int) -> String:
	var clean := NetProtocol.clean_name(p_name)
	if client_role == null:
		return "not_client"
	if clean == "":
		return "name_empty"
	player_name = clean
	color_index = NetProtocol.clean_color(p_color)
	if not client_role.identity_refused.is_connected(_on_identity_refused):
		client_role.identity_refused.connect(_on_identity_refused)
	client_role.set_identity(clean, color_index)
	return ""


func _on_identity_refused(key: String) -> void:
	if client_role != null:
		player_name = client_role.player_name
		color_index = client_role.color_index
	identity_refused.emit(key)


## Client: ready flag in the lobby.
func set_ready(on: bool) -> void:
	if client_role != null:
		client_role.set_ready(on)


# --- Share hints -------------------------------------------------------------------

## `server:oid` → {host, oid} (ip_hints.gd), {} if invalid.
static func parse_share_code(code: String) -> Dictionary:
	return IpHints.parse_share_code(code)


## noray share code `server:oid` ("" when not hosting through noray).
func share_code() -> String:
	if not is_host() or not _noray.hosting or _noray.oid == "":
		return ""
	return "%s:%s" % [noray_server, _noray.oid]


## {code, public ("ip:port" or ""), lan ["ip:port"…], upnp (key), upnp_args}
## for Txt.Net.share_lines(hints()).
func hints() -> Dictionary:
	var ext := public_ip if public_ip != "" else _upnp.external_ip
	var lan: Array[String] = []
	for ip in lan_ips:
		lan.append("%s:%d" % [ip, port])
	var address := "%s:%d" % [ext, port] if ext != "" else ""
	return {"code": share_code(), "public": address, "lan": lan, "upnp": _upnp.status_key,
			"upnp_args": {"port": port, "address": address}}
