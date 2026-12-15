extends RefCounted
## Lobby messages of a seated peer on the host (net_host.gd): READY (ready
## flag) and IDENTITY (the player renames / recolours itself from the
## lobby, validated by lobby_model.gd set_identity). Both are ignored during
## a match. A refused identity re-sends the lobby to that peer only, with
## the reason (`refused`), so its screen shows the host's values again.

const NetProtocol := preload("res://net/net_protocol.gd")


## [param host]: the NetHost receiving [param msg] (already shape-checked).
static func handle(host: RefCounted, peer: int, msg: Dictionary) -> void:
	if host.lobby.in_race:
		return
	match str(msg["t"]):
		NetProtocol.READY:
			if host.lobby.set_ready(peer, bool(msg["on"])):
				host.broadcast_lobby()
		NetProtocol.IDENTITY:
			var err: String = host.lobby.set_identity(peer, str(msg["name"]), int(msg["color"]))
			if err == "":
				host.broadcast_lobby()
			elif err != "same":
				host.transport.send(peer, {"t": NetProtocol.LOBBY, "lobby": host.lobby.public_view(), "refused": err})
