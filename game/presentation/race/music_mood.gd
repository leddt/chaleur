extends Node
## Race music context (audio/README.md "Contexts"), from what the screen shows
## rather than the core phase alone:
## - `race_calm` while players decide: plan, React choices, discard, hot-seat
##   handoffs, a remote seat or a bot thinking;
## - `race_tense` while a turn resolves on screen (from the plans reveal:
##   cards, moves, corners, slipstream…). Between two beats of the resolution
##   (a bot thinking, a human's React or discard choice) it holds
##   DWELL_BARS_RESOLVE bars, so a quick choice never flaps the mix and only a
##   long deliberation turns it calm (one switch); once planning comes back
##   (new round) it releases after DWELL_BARS;
## - on the final lap, `final_lap` while resolving and `final_lap_calm` (a
##   softer mix with a hint of its energy) while deciding;
## - `podium` once the race is over.
## Ignored beats (race.gd: « Passer » skips, and Instantanée speed with no
## local human) never start tension, so bot-only instant races do not pump the
## music; a human at Instantanée speed still gets the dwell after each reveal.
## Music.set_context starts each fade on the next bar line.

## Beats that mean "the turn is resolving" (other RESOLVE beats keep a tense
## mix going but never start one: a React click stays calm).
const TENSE_BEATS: Array[String] = [
	"plans_revealed", "turn_started", "cards_revealed", "flip", "speed_total", "move", "blocked",
	"slipstream", "corner", "spin_out", "lap", "finish_crossed", "direct_play",
]
const DWELL_BARS := 1.0
const DWELL_BARS_RESOLVE := 4.0
const FALLBACK_BAR_SECONDS := 2.0

## RaceViewModel (phase, laps, leader_lap), already advanced by each beat.
var vm: RefCounted
## The Music autoload (null: contexts are computed but sent nowhere).
var music: Node
## Last context sent.
var current: StringName = &""

var _busy := false
## A resolving beat played in the current director run.
var _run_tense := false
## Clock time until which the mix stays tense after a run (-1: none pending).
var _tense_until := -1.0


func setup(p_vm: RefCounted, p_music: Node) -> void:
	vm = p_vm
	music = p_music


## Starts the race's [param song] in the context the race is in (a resume may
## land on the final lap or the podium).
func start(song: StringName, now: float = clock()) -> void:
	current = context_at(now)
	if music != null:
		music.call(&"request", song, current)


## A beat starts (the view model already applied it). [param ignored]: the
## beat may not start or extend tension (skipped, or instant with no human
## watching); a new round still ends the run.
func on_beat(ev: Dictionary, ignored: bool, now: float = clock()) -> void:
	var type := str(ev.get("type", ""))
	if type == "round_started":
		_end_run(now)  # planning comes next
	elif not ignored and (type in TENSE_BEATS or (_is_tense(now) and _phase() == RacePhase.RESOLVE)):
		_run_tense = true
	refresh(now)


## The director starts or stops playing beats.
func on_busy(busy: bool, now: float = clock()) -> void:
	if busy == _busy:
		return
	_busy = busy
	if not busy:
		_end_run(now)
	refresh(now)


## Sends the context if it changed.
func refresh(now: float = clock()) -> void:
	if _tense_until >= 0.0 and now >= _tense_until:
		_tense_until = -1.0
	var ctx := context_at(now)
	if ctx == current:
		return
	current = ctx
	if music != null:
		music.call(&"set_context", ctx)


func context_at(now: float) -> StringName:
	if vm == null:
		return &"race_calm"
	if str(vm.get(&"phase")) == RacePhase.FINISHED:
		return &"podium"
	var tense := _is_tense(now)
	var laps := int(vm.get(&"laps"))
	if laps > 1 and int(vm.call(&"leader_lap")) >= laps:
		return &"final_lap" if tense else &"final_lap_calm"
	return &"race_tense" if tense else &"race_calm"


## How long tension outlives its last beat: longer while the turn is still
## resolving (a choice inside it), one bar when planning comes next.
func dwell_seconds() -> float:
	var bar := FALLBACK_BAR_SECONDS
	if music != null and music.has_method(&"bar_seconds"):
		bar = float(music.call(&"bar_seconds"))
	return (DWELL_BARS_RESOLVE if _phase() == RacePhase.RESOLVE else DWELL_BARS) * bar


static func clock() -> float:
	return Time.get_ticks_msec() / 1000.0


func _process(_delta: float) -> void:
	if _tense_until >= 0.0:
		refresh()


func _phase() -> String:
	return str(vm.get(&"phase")) if vm != null else ""


func _is_tense(now: float) -> bool:
	return _run_tense or (_tense_until >= 0.0 and now < _tense_until)


func _end_run(now: float) -> void:
	if _run_tense:
		_tense_until = now + dwell_seconds()
	_run_tense = false
