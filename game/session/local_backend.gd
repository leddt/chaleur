extends MatchBackend
## The engine runs on this device (solo, hot-seat, demo). See match_backend.gd.
##
## Device redaction: private events (`private_to`) keep their cards only when
## addressed to a local human. With no local human (spectator, all-bot demo)
## the device sees everything when `spectator_sees_all` is true.

const PUBLIC_VIEWER := -2

var engine: RaceEngine
var spectator_sees_all := true
var _viewers: Array[int] = []


func _init(p_engine: RaceEngine, viewers: Array[int]) -> void:
	engine = p_engine
	_viewers = viewers.duplicate()


func device_viewers() -> Array[int]:
	return _viewers.duplicate()


func drives_bots() -> bool:
	return true


func submit(player: int, cmd: Dictionary) -> CmdResult:
	var r := engine.submit(player, cmd)
	if not r.ok:
		return r
	var events := redact_for_device(r.events)
	var out := CmdResult.success(events)
	events_published.emit(events)
	return out


func check(player: int, cmd: Dictionary) -> CmdResult:
	return engine.check(player, cmd)


func options(player: int) -> Dictionary:
	return engine.options(player)


func preview_move(player: int, extra_speed: int, as_slipstream: bool = false, slip_boost: int = -1) -> Dictionary:
	return engine.preview_move(player, extra_speed, as_slipstream, slip_boost)


func snapshot(viewer: int) -> Dictionary:
	return engine.snapshot(viewer)


func pending_players() -> Array[int]:
	return engine.pending_players()


func phase() -> String:
	return engine.state.phase


func bot_command(player: int, level: int) -> Dictionary:
	return BotDriver.decide(engine, player, level)


func card_face(card_id: String) -> Dictionary:
	var def_id := engine.state.def_id_of(card_id)
	if def_id == "":
		return {}
	var face := CardDb.face(def_id)
	face["id"] = card_id
	return face


func setup_events() -> Array[Dictionary]:
	return redact_for_device(engine.setup_events())


func save_data() -> Dictionary:
	return engine.snapshot(RaceEngine.OMNISCIENT)


## The device's copy of [param events] (see class doc).
func redact_for_device(events: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var sees_all := _viewers.is_empty() and spectator_sees_all
	for ev in events:
		if sees_all or not ev.has("private_to") or int(ev["private_to"]) in _viewers:
			out.append(ev.duplicate(true))
		else:
			out.append(RaceEngine.Redaction.redact_event(ev, PUBLIC_VIEWER))
	return out
