extends "res://session/local_backend.gd"
## Host of an online match (session/README.md "Online"). The engine runs here
## (authoritative, drives bots, never saved). Besides the local device it
## serves remote seats: every accepted command is sent to each connected
## remote seat as its own `RaceEngine.redact(events, seat)` batch with a fresh
## view sync, BEFORE the local `events_published` (so nested bot commands
## triggered by the local publish never overtake it on the wire).
##
## The transport (net/) connects `outgoing` to its send function and feeds
## received match messages to `receive(peer, msg)`.

const MatchWire := preload("res://session/match_wire.gd")

## A message for remote peer [param peer] (match_wire.gd shapes).
signal outgoing(peer: int, msg: Dictionary)
## A bound peer asked for a full SYNC (Session answers with its stats).
signal resync_requested(seat: int)
## A remote command was refused (already reported to its peer).
signal remote_refused(peer: int, player: int, result: CmdResult)

## seat -> peer id of the connected remote player (absent while offline).
var _seat_peers: Dictionary = {}
## Seats of the match (the backend reads names / kinds for START / SEATS).
var _seats: Array[SeatInfo] = []
var _track_id := ""
## Player track document sent in START / SYNC ({} for a built-in track).
var _track_doc: Dictionary = {}


func _init(p_engine: RaceEngine, viewers: Array[int], seats: Array[SeatInfo], p_track_id: String,
		p_track_doc: Dictionary = {}) -> void:
	super(p_engine, viewers)
	spectator_sees_all = false
	_seats = seats
	_track_id = p_track_id
	_track_doc = p_track_doc


## The host device sees private state of its own humans only: snapshots
## for any other viewer (remote seats, bots, OMNISCIENT) are public.
func snapshot(viewer: int) -> Dictionary:
	return engine.snapshot(viewer if viewer in _viewers else PUBLIC_VIEWER)


## Options of a remote seat would list its hand: {} on the host device.
func options(player: int) -> Dictionary:
	if player >= 0 and player < _seats.size() and _seats[player].is_remote():
		return {}
	return engine.options(player)


## Online matches are never saved.
func save_data() -> Dictionary:
	return {}


## Binds a remote seat to a connected peer (start, rejoin).
func bind_seat(seat: int, peer: int) -> void:
	_seat_peers[seat] = peer


## The seat's peer left: nothing is sent to it until bind_seat again.
func unbind_seat(seat: int) -> void:
	_seat_peers.erase(seat)


## Peer of [param seat], 0 if none.
func peer_of(seat: int) -> int:
	return int(_seat_peers.get(seat, 0))


## Seat played by [param peer], -1 if none.
func seat_of(peer: int) -> int:
	for s: int in _seat_peers:
		if int(_seat_peers[s]) == peer:
			return s
	return -1


func submit(player: int, cmd: Dictionary) -> CmdResult:
	var r := engine.submit(player, cmd)
	if not r.ok:
		return r
	for seat: int in _seat_peers.keys():
		var batch := {"t": MatchWire.BATCH, "events": RaceEngine.redact(r.events, seat),
				"sync": MatchWire.sync_part(engine, seat, false)}
		outgoing.emit(int(_seat_peers[seat]), batch)
	var events := redact_for_device(r.events)
	_publish(events)
	return CmdResult.success(events)


## Sends the full state to the peer of [param seat]: kind START (with the
## setup events) when the match opens, SYNC on rejoin / resync. [param extra]
## is merged into the message (Session adds the public `stats`).
func send_sync(seat: int, kind: String = MatchWire.SYNC, extra: Dictionary = {}) -> void:
	var peer := peer_of(seat)
	if peer == 0:
		return
	var events: Array[Dictionary] = []
	if kind == MatchWire.START:
		events = RaceEngine.redact(engine.setup_events(), seat)
	var msg := {
		"t": kind, "viewer": seat, "track_id": _track_id,
		"seats": MatchWire.seats_for(_seats, seat), "events": events,
		"sync": MatchWire.sync_part(engine, seat, true),
	}
	if not _track_doc.is_empty():
		msg["track_doc"] = _track_doc
	msg.merge(extra)
	outgoing.emit(peer, msg)


## Tells every connected remote seat the current seat list (bot takeover…).
func send_seats() -> void:
	for seat: int in _seat_peers.keys():
		outgoing.emit(int(_seat_peers[seat]), {"t": MatchWire.SEATS, "seats": MatchWire.seats_for(_seats, seat)})


## A match message from [param peer]. Commands are accepted only for the
## seat this peer is bound to, after the shape check; refusals go back to it.
func receive(peer: int, msg: Dictionary) -> void:
	match str(msg.get("t", "")):
		MatchWire.CMD:
			_receive_cmd(peer, msg)
		MatchWire.RESYNC:
			var seat := seat_of(peer)
			if seat >= 0:
				resync_requested.emit(seat)


func _receive_cmd(peer: int, msg: Dictionary) -> void:
	var error := MatchWire.check_cmd(msg)
	var seq := int(msg["seq"]) if msg.get("seq") is int else -1
	var player := int(msg["p"]) if msg.get("p") is int else -1
	var r: CmdResult
	if error != "":
		r = CmdResult.fail(StringName(error))
	elif peer_of(player) != peer:
		r = CmdResult.fail(&"not_your_seat")
	else:
		r = submit(player, msg["cmd"])
	if not r.ok:
		outgoing.emit(peer, MatchWire.refused(seq, player, r.reason, r.reason_args))
		remote_refused.emit(peer, player, r)
