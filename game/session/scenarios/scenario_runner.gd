extends RefCounted
## Fast-forwards the pure rules engine of a Scenario (scenario.gd) until its
## condition holds: bots play with BotDriver at their seat level, humans with
## the scenario's policy (else BotDriver BALANCED). Deterministic for a seed.
## The result is save contents (SaveCodec shape, JSON round-tripped like a
## save read from disk) that Session.open_save_data() opens on the screens.
##
## Conditions read [member engine], [member last] (device events of the last
## command), [member journal] (every device event so far).

const LocalBackend := preload("res://session/local_backend.gd")
const MatchSetup := preload("res://session/match_setup.gd")
const MatchStats := preload("res://session/match_stats.gd")
const SaveCodec := preload("res://session/save_codec.gd")
const LaunchArgs := preload("res://session/launch_args.gd")
const Scenario := preload("res://session/scenarios/scenario.gd")

var scenario: Scenario
var engine: RaceEngine
var backend: LocalBackend
var model: TrackModel
var journal: Array[Dictionary] = []
var last: Array[Dictionary] = []
## Every command played: [player, command].
var commands: Array = []
var stats: MatchStats
var error := ""


## Runs [param sc]. Returns {"ok": bool, "error": String (clear sentence),
## "save": Dictionary, "live": {} or {"p": int, "cmd": Dictionary},
## "commands": int, "msec": int}.
static func run(sc: Scenario) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var r := new()
	var reached := r._start(sc) and r._forward(sc.max_commands)
	var out := {"ok": false, "error": "", "save": {}, "live": {}, "commands": r.commands.size(), "msec": 0}
	if reached and sc.live:
		if r.commands.is_empty():
			r.error = "the condition already holds at the start (a live scenario needs a command to play)"
			reached = false
		else:
			var played: Array = r.commands.back()
			var before := new()
			if before._start(sc) and before._replay(r.commands.slice(0, r.commands.size() - 1)):
				out["live"] = {"p": int(played[0]), "cmd": played[1]}
				r = before
			else:
				r.error = before.error
				reached = false
	if reached:
		out["ok"] = true
		out["save"] = r._save()
	else:
		out["error"] = "scenario '%s': %s" % [sc.name, r.error]
	out["msec"] = Time.get_ticks_msec() - t0
	return out


## Omniscient engine snapshot as stable JSON (determinism checks).
static func fingerprint(save: Dictionary) -> String:
	return JSON.stringify(save.get("snapshot", {}), "", true)


func _start(sc: Scenario) -> bool:
	scenario = sc
	model = TrackLibrary.from_document(sc.track_doc, sc.track) if not sc.track_doc.is_empty() else TrackLibrary.load(sc.track)
	if model == null:
		error = "track '%s' cannot be loaded" % sc.track
		return false
	var cfg := RaceConfig.make([], sc.laps, sc.seed_value)
	cfg.garage = LaunchArgs.garage_options(sc.garage)
	var setup := MatchSetup.sync_config(cfg, sc.seats, model)
	if str(setup["error"]) != "":
		error = "setup refused (%s)" % setup["error"]
		return false
	cfg = setup["config"]
	var race_track := model.to_race_track(cfg.laps)
	engine = RaceEngine.create(cfg, race_track)
	if engine == null:
		error = "engine refused the config (%s)" % RaceEngine.config_error(cfg, race_track)
		return false
	backend = LocalBackend.new(engine, sc.humans())
	stats = MatchStats.new(sc.seats.size())
	last = backend.setup_events()
	_record(last)
	return true


func _forward(cap: int) -> bool:
	while true:
		if scenario.until.call(self):
			return true
		if commands.size() >= cap:
			error = "condition not reached after %d commands (%s)" % [cap, describe()]
			return false
		if engine.state.phase == RacePhase.FINISHED:
			error = "race finished before the condition held (%s)" % describe()
			return false
		var pending := engine.pending_players()
		if pending.is_empty():
			error = "engine waits on nobody (%s)" % describe()
			return false
		if not _play(pending[0], _decide(pending[0])):
			return false
	return false


func _replay(list: Array) -> bool:
	for item: Array in list:
		if not _play(int(item[0]), item[1]):
			return false
	return true


func _decide(p: int) -> Dictionary:
	var seat: SeatInfo = scenario.seats[p]
	if seat.is_bot():
		return BotDriver.decide(engine, p, seat.bot_level)
	var cmd: Dictionary = scenario.policy.call(engine, p) if scenario.policy.is_valid() else {}
	return cmd if not cmd.is_empty() else BotDriver.decide(engine, p, SeatInfo.BALANCED)


func _play(p: int, cmd: Dictionary) -> bool:
	if cmd.is_empty():
		error = "no command for player %d (%s)" % [p, describe()]
		return false
	var r := backend.submit(p, cmd)
	if not r.ok:
		error = "command %s of player %d refused: %s (%s)" % [cmd, p, r.reason, describe()]
		return false
	commands.append([p, cmd])
	last = r.events
	_record(last)
	return true


func _record(events: Array[Dictionary]) -> void:
	journal.append_array(events)
	stats.add_events(events)


## Where the engine is, for error messages.
func describe() -> String:
	var s := engine.state
	return "phase %s, round %d, step %s, active %d, pending %s" % [s.phase, s.round_number, s.step, s.active(), engine.pending_players()]


## Save contents, JSON round-tripped exactly like a save read from disk.
func _save() -> Dictionary:
	var doc := model.document if TrackLibrary.is_user_id(scenario.track) else {}
	var data := SaveCodec.encode(engine.snapshot(RaceEngine.OMNISCIENT), scenario.track, scenario.seats, stats, journal, doc)
	data.erase("saved_at")
	var parsed: Variant = JSON.parse_string(JSON.stringify(data))
	return parsed if parsed is Dictionary else {}
