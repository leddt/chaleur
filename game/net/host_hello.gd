extends RefCounted
## HELLO of a peer without a seat on the host (net_host.gd): version and name
## checks, banned tokens, seat claim (or rejoin of a dropped seat), WELCOME.

const NetProtocol := preload("res://net/net_protocol.gd")


## [param host]: the NetHost receiving [param msg] from [param peer].
static func handle(host: RefCounted, peer: int, msg: Dictionary) -> void:
	var err := NetProtocol.check_hello(msg)
	if err == "" and str(msg["token"]) in host._banned:
		err = "kicked"
	var claim := {}
	if err == "":
		claim = host.lobby.claim(peer, str(msg["name"]), int(msg["color"]), str(msg["token"]))
		err = str(claim["error"])
	if err != "":
		host.transport.send(peer, {"t": NetProtocol.REFUSE, "reason": err})
		host._guard.kick_later(peer, host.KICK_DELAY)
		return
	host._guard.greeted(peer)
	var seat := int(claim["seat"])
	var previous := int(claim["previous"])
	if previous != 0 and previous != peer:
		host.transport.kick(previous)
	host.transport.send(peer, {"t": NetProtocol.WELCOME, "v": NetProtocol.PROTOCOL_VERSION, "seat": seat})
	host.broadcast_lobby()
	if host.lobby.in_race and host.session.is_host():
		host._drops.forget(seat)
		host.session.restore_remote_seat(seat, peer)
		host.seat_returned.emit(seat)
