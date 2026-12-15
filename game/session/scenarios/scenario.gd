extends RefCounted
## One QA scenario (session/scenarios/README.md): a race setup plus a target
## condition. ScenarioRunner fast-forwards the pure engine until [member until]
## holds, then the match opens on the real screens through the resume path
## (Session.open_save_data). Built by scenario_catalog.gd.

## Names of the default seats (same as Txt.UI.default_name, data only).
const NAMES: Array[String] = ["Léa", "Max", "Zoé", "Hugo", "Inès", "Noah"]

## snake_case id (`--scenario=<name>`).
var name := ""
## One line: what the screen shows.
var doc := ""
## Track id ("limoilou", "orsainville", "user:…").
var track := "limoilou"
## Player track: its document, embedded in the scenario's save (never read
## from disk); {} for built-in tracks.
var track_doc: Dictionary = {}
var seats: Array[SeatInfo] = []
## "off" | "draft" | "quick" (LaunchArgs.garage_options).
var garage := "off"
var laps := 1
var seed_value := 1
## func(run: ScenarioRunner) -> bool, checked before every command.
var until: Callable
## True: the match opens one command BEFORE the condition, and that command
## is played on screen (the director animates it). Bots play it themselves
## (deterministic); a human's command is submitted by the shot driver.
var live := false
## Live: take the shot this many seconds after the beat of this event type
## starts ("" = when the screen settles after the live command).
var shot_beat := ""
## Live: the beat's `p` must be this player (-1 = any).
var shot_player := -1
var shot_delay := 0.7
## Seconds the screen must stay idle before the shot (tweens, podium).
var settle := 0.8
## Scripted human choices: func(engine: RaceEngine, p: int) -> Dictionary,
## {} = BotDriver (BALANCED). Bots always use BotDriver at their seat level.
var policy: Callable
## Fast-forward cap (commands).
var max_commands := 8000


func setup(p_name: String, p_doc: String, p_track: String, p_seed: int, p_laps: int = 1) -> void:
	name = p_name
	doc = p_doc
	track = p_track
	seed_value = p_seed
	laps = p_laps


## Seats: [param human_count] human seats first, then bots up to [param count]
## (levels Équilibré / Agressif / Prudent in turn).
func with_seats(human_count: int, count: int) -> void:
	seats.clear()
	var levels := [SeatInfo.BALANCED, SeatInfo.AGGRESSIVE, SeatInfo.PRUDENT]
	for i in count:
		if i < human_count:
			seats.append(SeatInfo.human(NAMES[i], i))
		else:
			seats.append(SeatInfo.bot(NAMES[i], i, levels[i % levels.size()]))


func humans() -> Array[int]:
	var out: Array[int] = []
	for i in seats.size():
		if seats[i].is_human():
			out.append(i)
	return out
