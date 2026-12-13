extends RefCounted
## In-match wire messages between RemoteHostBackend (host) and ClientBackend
## (client). The transport (net/) only carries them; shapes are documented in
## net/README.md ("Match messages"). Every message is a Dictionary with a
## `"t"` type key; every received message is checked here before use.

const CommandGuard := preload("res://session/command_guard.gd")

const CMD := "cmd"          # client → host
const BATCH := "batch"      # host → client: events + sync
const START := "start"      # host → client: match opens (setup events)
const SYNC := "sync"        # host → client: full state (rejoin / resync)
const REFUSED := "refused"  # host → client: a command of this peer was refused
const SEATS := "seats"      # host → client: seat kinds changed (bot takeover)
const RESYNC := "resync"    # client → host: please send a SYNC

## Every match message type (net/ routes these to the backends).
const TYPES: Array[String] = [CMD, BATCH, START, SYNC, REFUSED, SEATS, RESYNC]
## Largest seat count on the wire.
const MAX_SEATS := 6


static func cmd(seq: int, player: int, command: Dictionary) -> Dictionary:
	return {"t": CMD, "seq": seq, "p": player, "cmd": command}


## "" if [param msg] is a well-formed `cmd`, else a reason key.
static func check_cmd(msg: Dictionary) -> String:
	if not (msg.get("seq") is int and msg.get("p") is int):
		return "bad_args"
	if int(msg["p"]) < 0 or int(msg["p"]) >= MAX_SEATS:
		return "unknown_player"
	if not CommandGuard.is_valid(msg.get("cmd")):
		return "bad_args"
	return ""


static func refused(seq: int, player: int, reason: StringName, args: Dictionary) -> Dictionary:
	return {"t": REFUSED, "seq": seq, "p": player, "reason": String(reason), "args": _plain(args)}


## Sync part of BATCH / START / SYNC: the viewer's snapshot (track removed
## unless [param with_track]), its options and who the race waits on.
static func sync_part(engine: RaceEngine, viewer: int, with_track: bool) -> Dictionary:
	var snap := engine.snapshot(viewer)
	if not with_track:
		snap.erase("track")
	return {"snap": snap, "opts": engine.options(viewer), "pending": engine.pending_players()}


## True when [param sync] has the documented shape.
static func check_sync(sync: Variant, need_track: bool) -> bool:
	if not sync is Dictionary:
		return false
	var d: Dictionary = sync
	if not (d.get("snap") is Dictionary and d.get("opts") is Dictionary and d.get("pending") is Array):
		return false
	var snap: Dictionary = d["snap"]
	if not (snap.get("players") is Array and snap.get("config") is Dictionary and snap.get("phase") is String):
		return false
	for p: Variant in d["pending"]:
		if not p is int:
			return false
	return not need_track or snap.get("track") is Dictionary


## "" if a host → client message is well formed, else "bad_message".
static func check_from_host(msg: Dictionary) -> String:
	var ok := false
	match str(msg.get("t", "")):
		BATCH:
			ok = msg.get("events") is Array and check_sync(msg.get("sync"), false)
		START, SYNC:
			ok = (msg.get("viewer") is int and msg.get("track_id") is String
					and msg.get("events") is Array and _seats_ok(msg.get("seats"))
					and check_sync(msg.get("sync"), true)
					and (not msg.has("track_doc") or msg["track_doc"] is Dictionary))
		REFUSED:
			ok = msg.get("p") is int and msg.get("reason") is String and msg.get("args") is Dictionary
		SEATS:
			ok = _seats_ok(msg.get("seats"))
	if ok and msg.get("events") is Array:
		for ev: Variant in msg["events"]:
			if not ev is Dictionary:
				return "bad_message"
	return "" if ok else "bad_message"


## Seats as seen by [param viewer]: its own seat is "human", bots stay "bot",
## every other seat is "remote".
static func seats_for(seats: Array[SeatInfo], viewer: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in seats.size():
		var d := seats[i].to_dict()
		if i == viewer:
			d["kind"] = "human"
		elif not seats[i].is_bot():
			d["kind"] = "remote"
		out.append(d)
	return out


static func _seats_ok(v: Variant) -> bool:
	if not v is Array or (v as Array).is_empty() or (v as Array).size() > MAX_SEATS:
		return false
	for s: Variant in v:
		if not (s is Dictionary and (s as Dictionary).get("name") is String):
			return false
	return true


static func _plain(args: Dictionary) -> Dictionary:
	var out := {}
	for k: Variant in args:
		var v: Variant = args[k]
		out[str(k)] = v if (v is int or v is String or v is bool or v is float or v is Array) else str(v)
	return out
