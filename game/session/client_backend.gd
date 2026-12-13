extends MatchBackend
## Client of an online match (session/README.md "Online"): no authoritative
## engine. `submit` sends the command to the host and returns ok with reason
## `&"sent"`; the host's verdict arrives as `events_published` (accepted, the
## events of everyone's commands, already redacted for this viewer by the
## host) or `command_refused`.
##
## Synchronous answers for the UI come from the last sync the host pushed
## with every batch: `snapshot` / `pending_players` / `phase` / `options(viewer)`
## are the host's own values (exact). `check` and `preview_move` run on a
## viewer engine rebuilt from that redacted snapshot (viewer_engine.gd: exact
## for positions, own hand and plan; hidden piles are placeholders), corrected
## by the host's options for the parameterless actions.

const MatchWire := preload("res://session/match_wire.gd")
const CommandGuard := preload("res://session/command_guard.gd")
const ViewerEngine := preload("res://session/viewer_engine.gd")

const PUBLIC_VIEWER := -2
## Commands whose verdict is entirely given by options().actions[type].
const OPTION_ONLY: Array[String] = ["boost", "adrenaline", "end_react", "unplan", "garage_ready"]

## A message for the host (match_wire.gd shapes).
signal outgoing(msg: Dictionary)
## A SYNC (rejoin / resync) replaced the state without events.
signal state_synced
## The host changed the seat list (e.g. a bot took over a dropped seat).
signal seats_received(seats: Array[Dictionary])

var viewer: int = -1
var _snap: Dictionary = {}
var _opts: Dictionary = {}
var _pending: Array[int] = []
var _track: Dictionary = {}
var _engine: RaceEngine
var _faces: Dictionary = {}
var _seq := 0
var _closed := false


## [param start] is a START or SYNC message (already checked).
func _init(start: Dictionary) -> void:
	viewer = int(start["viewer"])
	_apply_sync(start["sync"])


func device_viewers() -> Array[int]:
	return [viewer] as Array[int]


func submit(player: int, cmd: Dictionary) -> CmdResult:
	if _closed:
		return CmdResult.fail(&"not_connected")
	if player != viewer:
		return CmdResult.fail(&"not_your_seat")
	if not CommandGuard.is_valid(cmd):
		return CmdResult.fail(&"bad_args")
	_seq += 1
	outgoing.emit(MatchWire.cmd(_seq, player, cmd.duplicate(true)))
	var r := CmdResult.success()
	r.reason = &"sent"
	return r


func check(player: int, cmd: Dictionary) -> CmdResult:
	if player != viewer:
		return CmdResult.fail(&"not_your_seat")
	var type := str(cmd.get("type", ""))
	var action: Variant = (_opts.get("actions", {}) as Dictionary).get(type)
	if action is Dictionary:
		var a: Dictionary = action
		if not bool(a.get("ok", false)):
			var args := a.duplicate()
			args.erase("ok")
			args.erase("reason")
			return CmdResult.fail(StringName(str(a.get("reason", "wrong_phase"))), args)
		if type in OPTION_ONLY:
			return CmdResult.success()
	if _engine == null:
		return CmdResult.fail(&"wrong_phase")
	return _engine.check(player, cmd)


func options(player: int) -> Dictionary:
	if player == viewer:
		return _opts.duplicate(true)
	return _engine.options(player) if _engine != null else {}


func preview_move(player: int, extra_speed: int, as_slipstream: bool = false, slip_boost: int = -1) -> Dictionary:
	return _engine.preview_move(player, extra_speed, as_slipstream, slip_boost) if _engine != null else {}


func snapshot(p_viewer: int) -> Dictionary:
	var d := _snap.duplicate(true)
	if p_viewer != viewer:
		d.erase("me")
		d["viewer"] = p_viewer
	return d


func pending_players() -> Array[int]:
	return _pending.duplicate()


func phase() -> String:
	return str(_snap.get("phase", ""))


func card_face(card_id: String) -> Dictionary:
	return (_faces[card_id] as Dictionary).duplicate() if _faces.has(card_id) else {}


func close() -> void:
	_closed = true


## The viewer engine (tests, tools; never submit to it). May be null.
func viewer_engine() -> RaceEngine:
	return _engine


## A host → client match message (BATCH / SYNC / REFUSED / SEATS).
## Malformed messages are dropped (returns false).
func receive(msg: Dictionary) -> bool:
	if _closed or MatchWire.check_from_host(msg) != "":
		return false
	match str(msg["t"]):
		MatchWire.BATCH:
			_apply_sync(msg["sync"])
			var events: Array[Dictionary] = []
			events.assign(msg["events"])
			events_published.emit(events)
		MatchWire.SYNC, MatchWire.START:
			if int(msg["viewer"]) != viewer:
				return false
			_apply_sync(msg["sync"])
			state_synced.emit()
		MatchWire.REFUSED:
			command_refused.emit(int(msg["p"]), CmdResult.fail(StringName(str(msg["reason"])), msg["args"]))
		MatchWire.SEATS:
			var seats: Array[Dictionary] = []
			seats.assign(msg["seats"])
			seats_received.emit(seats)
	return true


## Asks the host for a full SYNC.
func request_resync() -> void:
	if not _closed:
		outgoing.emit({"t": MatchWire.RESYNC})


func _apply_sync(sync: Dictionary) -> void:
	_snap = sync["snap"]
	if _snap.get("track") is Dictionary:
		_track = _snap["track"]
	else:
		_snap["track"] = _track.duplicate(true)
	_opts = sync["opts"]
	_pending.assign(sync["pending"])
	_remember_faces()
	_engine = ViewerEngine.build(_snap)


func _remember_faces() -> void:
	var lists: Array = []
	var me: Variant = _snap.get("me")
	if me is Dictionary:
		for key: String in ["hand", "play", "discard"]:
			lists.append((me as Dictionary).get(key, []))
	for pd: Variant in _snap.get("players", []):
		if pd is Dictionary:
			lists.append((pd as Dictionary).get("play", []))
			lists.append([(pd as Dictionary).get("discard_top")])
	var g: Variant = _snap.get("garage")
	if g is Dictionary:
		lists.append((g as Dictionary).get("market", []))
		for picks: Variant in (g as Dictionary).get("drafted", []):
			lists.append(picks)
	for cards: Variant in lists:
		if cards is Array:
			for c: Variant in cards:
				if c is Dictionary and (c as Dictionary).has("id"):
					_faces[str(c["id"])] = c
