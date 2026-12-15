extends "res://session/session_local.gd"
## The current match (autoload `Session`, DESIGN §5.1). Screens talk only to
## this node; the engine runs behind a MatchBackend. Local lifecycle, commands,
## bot pump, save and match signals: session_local.gd. Queries: session_view.gd.
## This file: online matches (built by the Net autoload, never saved).
## Contract and pacing rules: session/README.md.

## Online: a seat changed kind (a bot took over a dropped remote seat, or its
## player came back). Read `seats` again; pump if bots_pending().
signal seats_changed

const RemoteHostBackend := preload("res://session/remote_host_backend.gd")
const ClientBackend := preload("res://session/client_backend.gd")
const MatchWire := preload("res://session/match_wire.gd")


## Hosts an online match: like start_local, but [param p_seats] may hold
## REMOTE seats, bound to transport peers by [param seat_peers] (seat -> peer
## id). Each bound peer is sent its START message. Never saved.
## [param before_start] is called with the new backend before any message is
## emitted: connect its `outgoing(peer, msg)` signal there.
func start_host(race_config: RaceConfig, p_track_id: String, p_seats: Array[SeatInfo],
		seat_peers: Dictionary, before_start: Callable = Callable()) -> bool:
	var picked := MatchTrack.for_start(p_track_id)
	last_error = str(picked["error"])
	if last_error != "":
		return false
	var model: TrackModel = picked["model"]
	var setup := MatchSetup.sync_config(race_config, p_seats, model, true)
	last_error = str(setup["error"])
	if last_error != "":
		return false
	var cfg: RaceConfig = setup["config"]
	var engine := RaceEngine.create(cfg, model.to_race_track(cfg.laps))
	if engine == null:
		last_error = RaceEngine.config_error(cfg, model.to_race_track(cfg.laps))
		return false
	var factory := func(humans: Array[int]) -> MatchBackend:
		return RemoteHostBackend.new(engine, humans, seats, p_track_id, MatchTrack.document_of(p_track_id, model))
	_open(factory, p_track_id, model, p_seats, cfg)
	_persist = false
	_stats = MatchStats.new(p_seats.size())
	var backend: RemoteHostBackend = _backend
	backend.resync_requested.connect(_send_sync)
	if before_start.is_valid():
		before_start.call(backend)
	for seat_index: int in seat_peers:
		if seat_index >= 0 and seat_index < seats.size() and seats[seat_index].is_remote():
			backend.bind_seat(seat_index, int(seat_peers[seat_index]))
			backend.send_sync(seat_index, MatchWire.START)
	_publish(backend.setup_events())
	_after_change()
	return true


## Opens the client side of an online match from the host's START (or SYNC,
## on rejoin) message. False + last_error ("bad_message", "track": unknown
## built-in id, or a player track whose `track_doc` is missing / refused by
## TrackDocGuard). The client never needs a player track's file.
## [param before_start] is called with the ClientBackend before any event.
func start_client(msg: Dictionary, before_start: Callable = Callable()) -> bool:
	last_error = ""
	if MatchWire.check_from_host(msg) != "" or not str(msg["t"]) in [MatchWire.START, MatchWire.SYNC]:
		last_error = "bad_message"
		return false
	var model := MatchTrack.for_client(str(msg["track_id"]), msg.get("track_doc"))
	if model == null:
		last_error = "track"
		return false
	var p_seats := SeatInfo.list_from_dicts(msg["seats"])
	var sync: Dictionary = msg["sync"]
	var cfg := RaceConfig.from_dict(sync["snap"]["config"])
	var backend := ClientBackend.new(msg)
	_open(func(_humans: Array[int]) -> MatchBackend: return backend, str(msg["track_id"]), model, p_seats, cfg)
	_persist = false
	_stats = MatchStats.new(p_seats.size())
	backend.state_synced.connect(_on_client_synced)
	backend.seats_received.connect(_on_client_seats)
	if before_start.is_valid():
		before_start.call(backend)
	if msg.get("stats") is Dictionary:
		_stats.load_dict(msg["stats"])
	var events: Array[Dictionary] = []
	events.assign(msg["events"])
	if not events.is_empty():
		_publish(events)
	_after_change()
	return true


## Host: a bot of [param level] takes over remote seat [param p] (its player
## dropped). Clients are told; the presentation pumps on `seats_changed`.
func take_over_seat(p: int, level: int = SeatInfo.BALANCED) -> bool:
	if not is_host() or seat(p) == null or not seats[p].is_remote():
		return false
	var backend: RemoteHostBackend = _backend
	backend.unbind_seat(p)
	seats[p] = SeatInfo.bot(seats[p].name, seats[p].color_index, level)
	backend.send_seats()
	seats_changed.emit()
	_after_change()
	return true


## Host: the player of seat [param p] is back on [param peer] (same token).
## The seat becomes REMOTE again (even after a bot took it over) and the peer
## gets a full SYNC.
func restore_remote_seat(p: int, peer: int) -> bool:
	if not is_host() or seat(p) == null or seats[p].is_human():
		return false
	var backend: RemoteHostBackend = _backend
	if not seats[p].is_remote():
		seats[p] = SeatInfo.make(seats[p].name, seats[p].color_index, SeatInfo.Kind.REMOTE)
		seats_changed.emit()
	backend.bind_seat(p, peer)
	_send_sync(p)
	backend.send_seats()
	return true


## Host: the remote seat [param p] lost its peer (nothing is sent to it).
func unbind_remote_seat(p: int) -> void:
	if is_host():
		(_backend as RemoteHostBackend).unbind_seat(p)


## Host: full state for remote seat [param p], with the public stats so far.
func _send_sync(p: int) -> void:
	(_backend as RemoteHostBackend).send_sync(p, MatchWire.SYNC, {"stats": _stats.to_dict()})


func _on_client_synced() -> void:
	_dirty = true
	var now := _backend.phase()
	if now != _phase:
		_phase = now
		phase_changed.emit(now)
	_after_change()


func _on_client_seats(dicts: Array[Dictionary]) -> void:
	var fresh := SeatInfo.list_from_dicts(dicts)
	if fresh.size() != seats.size():
		return
	for i in fresh.size():
		seats[i] = fresh[i]
	seats_changed.emit()
