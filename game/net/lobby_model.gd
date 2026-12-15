extends RefCounted
## Host-side lobby: seats defined by the host (local humans, bots, open
## remote seats), who holds each remote seat, ready flags, race settings.
## Pure data, no network (net_host.gd drives it).
## Seat stability: a seat index never changes once assigned. A remote seat
## keeps its holder's reconnect token: during a match, a peer that comes back
## with the same token gets the same seat. In the lobby, a peer that leaves
## frees its seat (it reopens for anyone).

const NetProtocol := preload("res://net/net_protocol.gd")
const MAX_SEATS := 6

## One entry per seat: {kind: "human"|"bot"|"remote", name, color_index, bot_level,
## handicap, peer: int (0 = nobody), token: String ("" = open), ready: bool}.
var slots: Array[Dictionary] = []
var track_id := "limoilou"
## Display name of the track (public view `track_name`; "" = the id).
var track_name := "Limoilou"
## Player track document for the clients' preview ({} for a built-in track).
var track_doc: Dictionary = {}
## 0 = the track's default laps.
var laps := 0
var garage: Dictionary = {"enabled": false, "regular": true, "advanced": false, "quick_start": false}
## A match is running (claims need a known token).
var in_race := false


## Host (re)defines the seats. Refused ("seat_taken") if a remote seat held
## by a player would move or change kind; held seats keep their holder (and
## its name and colour). Two cars never share a colour: a clash moves the
## later seat to the first free colour (as the local setup does).
func set_seats(seats: Array[SeatInfo], p_handicaps: Array[int] = []) -> String:
	if seats.is_empty() or seats.size() > MAX_SEATS:
		return "player_count"
	for i in slots.size():
		if _held(i) and (i >= seats.size() or not seats[i].is_remote()):
			return "seat_taken"
	var fresh: Array[Dictionary] = []
	for i in seats.size():
		var s := seats[i]
		var handicap := p_handicaps[i] if i < p_handicaps.size() else 0
		var slot := {"kind": s.kind_key(), "name": s.name, "color_index": s.color_index,
				"bot_level": s.bot_level, "handicap": handicap,
				"peer": 0, "token": "", "ready": not s.is_remote()}
		if i < slots.size() and _held(i):
			for k: String in ["name", "color_index", "peer", "token", "ready"]:
				slot[k] = slots[i][k]
		elif s.is_remote():
			slot["name"] = ""
		fresh.append(slot)
	slots = fresh
	for i in slots.size():
		if not _held(i) and not _open(i):
			slots[i]["color_index"] = _free_color(NetProtocol.clean_color(int(slots[i]["color_index"])), i, i)
	return ""


## A seated player renames / recolours itself from the lobby. "" (changed),
## "same", or a refusal: "match_running", "not_registered", "bad_name",
## "name_taken" (another driver has it, case ignored, as the local setup),
## "color_taken" (another car has it).
func set_identity(peer: int, player_name: String, color: int) -> String:
	if in_race:
		return "match_running"
	var seat := seat_of_peer(peer)
	var clean := NetProtocol.clean_name(player_name)
	if seat < 0 or clean == "":
		return "not_registered" if seat < 0 else "bad_name"
	if _name_used(clean, seat):
		return "name_taken"
	if color < 0 or color >= NetProtocol.COLOR_COUNT or _free_color(color, seat) != color:
		return "color_taken"
	if slots[seat]["name"] == clean and int(slots[seat]["color_index"]) == color:
		return "same"
	slots[seat]["name"] = clean
	slots[seat]["color_index"] = color
	return ""


## A registered peer asks for a seat. Returns {"seat": int, "error": String,
## "rejoin": bool}. A known token gets its seat back (lobby or match); else
## the first open remote seat (refused during a match).
func claim(peer: int, player_name: String, color: int, token: String) -> Dictionary:
	for i in slots.size():
		if slots[i]["token"] == token and token != "":
			var previous := int(slots[i]["peer"])
			slots[i]["peer"] = peer
			return {"seat": i, "error": "", "rejoin": true, "previous": previous}
	if in_race:
		return {"seat": -1, "error": "match_running", "rejoin": false, "previous": 0}
	for i in slots.size():
		if slots[i]["kind"] == "remote" and slots[i]["token"] == "":
			slots[i]["peer"] = peer
			slots[i]["token"] = token
			slots[i]["name"] = NetProtocol.clean_name(player_name)
			slots[i]["color_index"] = _free_color(NetProtocol.clean_color(color), i)
			slots[i]["ready"] = false
			return {"seat": i, "error": "", "rejoin": false, "previous": 0}
	return {"seat": -1, "error": "lobby_full", "rejoin": false, "previous": 0}


## [param peer] left. In the lobby its seat reopens; during a match the seat
## keeps its token (rejoin). Returns the seat, -1 if the peer had none.
func release(peer: int) -> int:
	var seat := seat_of_peer(peer)
	if seat < 0:
		return -1
	slots[seat]["peer"] = 0
	if not in_race:
		_reopen(seat)
	return seat


## True when the flag of [param peer]'s seat changed.
func set_ready(peer: int, on: bool) -> bool:
	var seat := seat_of_peer(peer)
	if seat < 0 or bool(slots[seat]["ready"]) == on:
		return false
	slots[seat]["ready"] = on
	return true


func seat_of_peer(peer: int) -> int:
	if peer == 0:
		return -1
	for i in slots.size():
		if int(slots[i]["peer"]) == peer:
			return i
	return -1


func peer_of_seat(seat: int) -> int:
	return int(slots[seat]["peer"]) if seat >= 0 and seat < slots.size() else 0


## Connected remote peers (seat order).
func peers() -> Array[int]:
	var out: Array[int] = []
	for s in slots:
		if int(s["peer"]) != 0:
			out.append(int(s["peer"]))
	return out


## "" when the host may start: every remote seat held, connected and ready,
## no two drivers with the same name.
func can_start() -> String:
	if slots.is_empty():
		return "player_count"
	for i in slots.size():
		if not _open(i) and _name_used(str(slots[i]["name"]), i):
			return "name_taken"
	for s in slots:
		if s["kind"] == "remote":
			if s["token"] == "" or int(s["peer"]) == 0:
				return "seats_open"
			if not s["ready"]:
				return "not_ready"
	return ""


## Seats for Session.start_host (remote seats as REMOTE).
func seat_infos() -> Array[SeatInfo]:
	var out: Array[SeatInfo] = []
	for s in slots:
		out.append(SeatInfo.make(str(s["name"]), int(s["color_index"]),
				SeatInfo.kind_from_key(str(s["kind"])), int(s["bot_level"])))
	return out


## seat -> peer for the connected remote seats.
func seat_peers() -> Dictionary:
	var out := {}
	for i in slots.size():
		if slots[i]["kind"] == "remote" and int(slots[i]["peer"]) != 0:
			out[i] = int(slots[i]["peer"])
	return out


func handicaps() -> Array[int]:
	var out: Array[int] = []
	for s in slots:
		out.append(int(s["handicap"]))
	return out


## Back to the lobby after a match: seats whose player is gone reopen,
## remote players must confirm "ready" again ([param keep_ready]: connected
## players keep their flag, for a rematch straight from the results).
func end_race(keep_ready: bool = false) -> void:
	in_race = false
	for i in slots.size():
		if slots[i]["kind"] == "remote":
			if int(slots[i]["peer"]) == 0:
				_reopen(i)
			elif not keep_ready:
				slots[i]["ready"] = false


## What every client sees: no peer ids, no tokens, no seed.
func public_view() -> Dictionary:
	var seats: Array[Dictionary] = []
	for s in slots:
		seats.append({"kind": s["kind"], "name": s["name"], "color_index": s["color_index"],
				"bot_level": s["bot_level"], "handicap": s["handicap"], "ready": s["ready"],
				"open": s["kind"] == "remote" and s["token"] == "",
				"connected": s["kind"] != "remote" or int(s["peer"]) != 0})
	var view := {"track_id": track_id, "track_name": track_name if track_name != "" else track_id,
			"track_builtin": not track_id.begins_with(TrackLibrary.USER_PREFIX),
			"laps": laps, "garage": garage.duplicate(), "in_race": in_race, "seats": seats}
	if not track_doc.is_empty():
		view["track_doc"] = track_doc
	return view


func _held(i: int) -> bool:
	return slots[i]["kind"] == "remote" and slots[i]["token"] != ""


func _reopen(i: int) -> void:
	slots[i]["token"] = ""
	slots[i]["name"] = ""
	slots[i]["ready"] = false


## Another driver than seat [param seat] is called [param n] (case ignored).
func _name_used(n: String, seat: int) -> bool:
	for i in slots.size():
		if i != seat and not _open(i) and str(slots[i]["name"]).to_lower() == n.to_lower():
			return true
	return false


func _open(i: int) -> bool:
	return slots[i]["kind"] == "remote" and slots[i]["token"] == ""


## [param wanted] if no other car uses it, else the first free colour.
## [param before] >= 0: only held seats and seats before it count (set_seats).
func _free_color(wanted: int, seat: int, before: int = -1) -> int:
	var used: Array[int] = []
	for i in slots.size():
		if i != seat and not _open(i) and (before < 0 or i < before or _held(i)):
			used.append(int(slots[i]["color_index"]))
	if not wanted in used:
		return wanted
	for c in NetProtocol.COLOR_COUNT:
		if not c in used:
			return c
	return wanted
