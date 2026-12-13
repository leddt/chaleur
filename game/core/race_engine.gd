class_name RaceEngine
extends RefCounted
## The only entry point of the rules engine (DESIGN §3). Pure and deterministic
## given the config seed. See core/README.md for commands, options, events,
## reasons and snapshot shapes.

const RaceSetup := preload("res://core/setup/race_setup.gd")
const Commands := preload("res://core/commands.gd")
const OptionsBuilder := preload("res://core/view/options_builder.gd")
const SnapshotCodec := preload("res://core/view/snapshot_codec.gd")
const Redaction := preload("res://core/view/redaction.gd")
const MovePreview := preload("res://core/view/move_preview.gd")
const Draft := preload("res://core/garage/draft.gd")

## Viewer id for snapshots/redaction that see everything (save/load, host).
const OMNISCIENT := -1

## Full race state. Read-only for callers (tests may stage scenarios with it).
var state: RaceState
var _setup_events: Array[Dictionary] = []


## Builds a race (grid, decks, starting hands, round 1). With the Garage
## module, the race opens on the draft instead (or deals the quick-start
## upgrades first). Returns null when the config is invalid
## (`RaceEngine.config_error` tells why).
static func create(config: RaceConfig, track: RaceTrack) -> RaceEngine:
	if not config_error(config, track).is_empty():
		return null
	var e := RaceEngine.new()
	e.state = RaceSetup.create_state(config, track)
	if config.garage_enabled():
		Draft.start(e.state)
	else:
		RaceSetup.begin_race(e.state)
	e._setup_events = e.state.take_events()
	return e


## Why `config` cannot start on `track`: "" if valid, else "player_count",
## "track" or "garage_pool" (draft with neither Regular nor Advanced cards).
static func config_error(config: RaceConfig, track: RaceTrack) -> String:
	var error := RaceSetup.config_error(config, track)
	if error.is_empty():
		error = Draft.config_error(config)
	return error


## Events produced by `create` (race_started, then either the private
## starting draws and round_started, or the Garage draft opening). Omniscient: redact before sending to a viewer.
func setup_events() -> Array[Dictionary]:
	return _setup_events.duplicate(true)


## Validates and applies `cmd` from `player`. Returns the events produced
## (omniscient; use `redact` per viewer).
func submit(player: int, cmd: Dictionary) -> CmdResult:
	var r := check(player, cmd)
	if not r.ok:
		return r
	Commands.apply(state, player, cmd)
	return CmdResult.success(state.take_events())


## Dry run of `submit`: same verdict, no mutation, no events.
func check(player: int, cmd: Dictionary) -> CmdResult:
	if player < 0 or player >= state.players.size():
		return CmdResult.fail(&"unknown_player")
	return Commands.validate(state, player, cmd)


## What `player` can do now (shape in core/README.md).
func options(player: int) -> Dictionary:
	return OptionsBuilder.build(state, player)


## Players the race is waiting on.
func pending_players() -> Array[int]:
	var out: Array[int] = []
	match state.phase:
		RacePhase.DRAFT, RacePhase.GARAGE_REVIEW:
			out = Draft.pending(state)
		RacePhase.PLAN:
			for p in state.racing():
				if not p.planned:
					out.append(p.id)
		RacePhase.RESOLVE:
			if state.awaiting:
				out.append(state.active())
	return out


## Viewer-redacted state (`OMNISCIENT` = everything, for save/load).
func snapshot(viewer: int) -> Dictionary:
	return SnapshotCodec.snapshot(state, viewer)


## Restores an engine from an omniscient snapshot; null if `d` is redacted.
static func from_snapshot(d: Dictionary) -> RaceEngine:
	var s := SnapshotCodec.load_state(d)
	if s == null:
		return null
	var e := RaceEngine.new()
	e.state = s
	return e


## The viewer's version of `events` (private fields stripped for others).
static func redact(events: Array[Dictionary], viewer: int) -> Array[Dictionary]:
	return Redaction.redact(events, viewer)


## Movement forecast for UI hints (see core/README.md, "preview_move").
func preview_move(player: int, extra_speed: int, as_slipstream: bool = false, slip_boost: bool = true) -> Dictionary:
	return MovePreview.preview(state, player, extra_speed, as_slipstream, slip_boost)
