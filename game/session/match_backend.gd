class_name MatchBackend
extends RefCounted
## Where a match actually runs, behind `Session` (DESIGN §5.1). The Session
## talks to exactly one backend; screens never see it.
##
## Implementations:
## - `LocalBackend` (local_backend.gd): the engine runs on this device (solo,
##   hot-seat, demo). Authoritative, drives bots, saveable.
## - `RemoteHostBackend` (remote_host_backend.gd): a LocalBackend whose engine
##   also serves remote seats: sends each remote viewer
##   `RaceEngine.redact(events, viewer)` + its view sync, and refuses commands
##   from peers for seats they do not hold. Never saved by Session.
## - `ClientBackend` (client_backend.gd): no engine. `submit` sends the command
##   to the host and returns `CmdResult` ok with no events and
##   `reason = &"sent"`; the host's verdict arrives later as
##   `events_published` (accepted) or `command_refused` (refused). `options` /
##   `snapshot` read the last state the host synced; `check` / `preview_move`
##   run on a viewer engine (viewer_engine.gd). `drives_bots()` is false (the
##   host runs bots) and `save_data()` is `{}`.
##
## Contract for every backend: emit `events_published` with events already
## redacted for this device's viewers (`device_viewers()`), in engine order,
## after the state they describe is visible through `snapshot` / `options`.

## A batch of events for this device (already redacted), in order.
signal events_published(events: Array[Dictionary])
## A command was refused after `submit` returned (asynchronous backends only).
signal command_refused(player: int, result: CmdResult)


## Emits [signal events_published] (subclasses call this, never emit directly).
func _publish(events: Array[Dictionary]) -> void:
	events_published.emit(events)


## Emits [signal command_refused] (asynchronous backends).
func _refuse(player: int, result: CmdResult) -> void:
	command_refused.emit(player, result)


## Players whose private information this device may see.
func device_viewers() -> Array[int]:
	return []


## True when the engine runs here (bots are driven by Session through
## `bot_command`).
func drives_bots() -> bool:
	return false


## Submits a command. Accepted events are announced via `events_published`.
func submit(_player: int, _cmd: Dictionary) -> CmdResult:
	return CmdResult.fail(&"wrong_phase")


## Dry run (no events). Asynchronous backends may only pre-check.
func check(_player: int, _cmd: Dictionary) -> CmdResult:
	return CmdResult.fail(&"wrong_phase")


func options(_player: int) -> Dictionary:
	return {}


func preview_move(_player: int, _extra_speed: int, _as_slipstream: bool = false, _slip_boost: int = -1) -> Dictionary:
	return {}


## Engine snapshot for [param viewer] (only viewers this device may see).
func snapshot(_viewer: int) -> Dictionary:
	return {}


func pending_players() -> Array[int]:
	return []


## RacePhase string ("" before the first sync).
func phase() -> String:
	return ""


## Next command of a bot seat ({} when it has nothing to do or cannot decide here).
func bot_command(_player: int, _level: int) -> Dictionary:
	return {}


## Public face of a card id ({} if unknown to this device).
func card_face(_card_id: String) -> Dictionary:
	return {}


## Events of the match setup, already redacted (published by Session at start).
func setup_events() -> Array[Dictionary]:
	return []


## Omniscient snapshot to save, or {} if this backend cannot be saved.
func save_data() -> Dictionary:
	return {}


## Stops network activity, if any.
func close() -> void:
	pass
