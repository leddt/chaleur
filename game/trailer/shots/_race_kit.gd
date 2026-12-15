extends "res://trailer/trailer_shot.gd"
## Shared helpers of the trailer "race" shots (S01, S05, S07-S10, S18-S20;
## tools/trailer/storyboard.md). Not a shot itself (capture.sh skips `_*`).
## - Storyboard clock: every race shot has HANDLE s of footage before its
##   storyboard beat 1 and after its last beat, so the edit can trim on the
##   beat: `sb(n)` is the footage time of storyboard beat n (144 BPM).
## - Moments: `moment(...)` = a scenario opened right before the k-th command
##   of a deterministic fast-forward (that command plays live on screen).
## - Cue points: `hold_before(type, p)` freezes the director just before a
##   beat (between beats, like the pause menu does), `cue()` lets it go, so
##   a key beat lands exactly on a storyboard beat.
## - HUD: `board_only()` hides the HUD (kept hidden) but keeps the game's
##   turn banners; `reveal([&"strip"])` / `conceal([&"action"])` per part.
## - Pacing: `pace(x)` / `pace_by_beat({"move": 1.6, "turn_started": 0.0}, 6)`
##   = the player's speed setting per beat (0 = instant, like « Passer »).
## - Camera / geometry: `cam_follow(p, k, s, screen_offset)`, `shown_progress(p)`,
##   `finish_line_point()`, `past_finish_line(p)`.

const HANDLE := 1.0
const BPM := 144.0

var _holds: Array[Dictionary] = []
var _hooked := false
var _hidden: Array[StringName] = []
var _beat_pace: Dictionary = {}
var _other_pace := 1.0


func _init() -> void:
	bpm = BPM


## Footage time of storyboard beat [param n] (1 = first beat of the shot).
func sb(n: float) -> float:
	return HANDLE + (n - 1.0) * 60.0 / BPM


func at_sb(n: float) -> void:
	await at(sb(n))


## Total duration for a shot of [param beats] storyboard beats + handles.
func sb_duration(beats: int) -> float:
	return beats * 60.0 / BPM + 2.0 * HANDLE


## A scenario opened right before command [param k] of the fast-forward
## (deterministic: bots with BotDriver, humans with [param policy] or
## BotDriver BALANCED). Command k is the scenario's live command.
func moment(track: String, seed_value: int, laps: int, humans: int, count: int, k: int,
		policy: Callable = Callable()) -> Scenario:
	var s := Scenario.new()
	s.setup("trailer_%s" % id, "trailer moment", track, seed_value, laps)
	s.with_seats(humans, count)
	s.policy = policy
	s.until = func(run: Runner) -> bool: return run.commands.size() >= k
	s.live = true
	return s


# --- Director cue points -----------------------------------------------------

## Freezes the director right before the next beat of [param type] (seat
## [param p], -1 any) starts. `await held_at()` then `cue()` to play it.
func hold_before(type: String, p: int = -1) -> void:
	_hook()
	_holds.append({"type": type, "p": p})
	_check_front()


## True once the director is frozen in front of a hold_before() beat.
func is_held() -> bool:
	var r := race()
	return r != null and r.director.held and _front_matches_any()


func held_at(timeout: float = 20.0) -> bool:
	return await wait_until(is_held, timeout)


## Releases the frozen director (the held beat starts this frame).
func cue() -> void:
	var r := race()
	if r == null:
		return
	var front := _front()
	for i in _holds.size():
		if _matches(_holds[i], front):
			_holds.remove_at(i)
			break
	r.director.held = false


func _hook() -> void:
	if _hooked or race() == null:
		return
	_hooked = true
	race().director.beat_started.connect(func(_ev: Dictionary) -> void: _check_front())
	Session.events_published.connect(func(_e: Array[Dictionary]) -> void: _check_front())


func _check_front() -> void:
	var r := race()
	if r != null and _front_matches_any():
		r.director.held = true


func _front() -> Dictionary:
	var r := race()
	if r == null:
		return {}
	var q: Array = r.director.get(&"_queue")
	return q[0] if not q.is_empty() else {}


func _front_matches_any() -> bool:
	var front := _front()
	for h in _holds:
		if _matches(h, front):
			return true
	return false


func _matches(h: Dictionary, ev: Dictionary) -> bool:
	return not ev.is_empty() and str(ev.get("type", "")) == str(h["type"]) \
			and (int(h["p"]) < 0 or int(ev.get("p", -1)) == int(h["p"]))


# --- HUD ---------------------------------------------------------------------

const HUD_PARTS: Array[StringName] = [&"top_bar", &"standings", &"cockpit", &"action", &"strip",
	&"captions", &"hints", &"forecast", &"recenter_button", &"fx_layer"]

## Hides the race HUD around the board for the rest of the shot (kept hidden:
## beats re-show some parts, e.g. the played strip), keeping the turn banners.
## board_only(false) gives it back (fade over [param seconds]).
func board_only(on: bool = true, seconds: float = 0.0) -> void:
	if on:
		_hidden = HUD_PARTS.duplicate()
	else:
		reveal(HUD_PARTS.duplicate(), seconds)
	if not RenderingServer.frame_pre_draw.is_connected(_enforce_hidden):
		RenderingServer.frame_pre_draw.connect(_enforce_hidden)
	_enforce_hidden()


## Fades HUD parts back in (names of RaceHud members, e.g. [&"cockpit"]).
func reveal(parts: Array, seconds: float = 0.3) -> void:
	if race() == null:
		return
	for n: Variant in parts:
		_hidden.erase(StringName(n))
		var w: CanvasItem = race().hud.get(StringName(n))
		create_tween().tween_property(w, ^"modulate:a", 1.0, maxf(seconds, 0.01))


## Fades HUD parts out and keeps them hidden.
func conceal(parts: Array, seconds: float = 0.3) -> void:
	if race() == null:
		return
	for n: Variant in parts:
		var w: CanvasItem = race().hud.get(StringName(n))
		var tw := create_tween()
		tw.tween_property(w, ^"modulate:a", 0.0, maxf(seconds, 0.01))
		tw.tween_callback(func() -> void: _hidden.append(StringName(n)))


func _enforce_hidden() -> void:
	if race() == null:
		return
	for n in _hidden:
		(race().hud.get(n) as CanvasItem).modulate.a = 0.0


## Moves onto car [param p] and tracks it, the car drawn [param screen_offset]
## px (1080p frame / 1.5 = logical) away from the screen centre.
func cam_follow(p: int, zoom_k: float, seconds: float = 1.0, screen_offset: Vector2 = Vector2.ZERO,
		trans: Tween.TransitionType = Tween.TRANS_SINE, ease_type: Tween.EaseType = Tween.EASE_IN_OUT) -> void:
	var z := cam().fit_zoom() * zoom_k
	cam().move(func() -> Vector2: return car_point(p) - screen_offset / z, z, seconds, true, trans, ease_type)


## Progress (space, fractional while it drives) of car [param p] as drawn.
func shown_progress(p: int) -> float:
	var b := board()
	var token: Node = b._tokens.get(p) if b != null else null
	return float(token.get(&"progress")) if token != null else float(car_progress(p))


## Per-beat pacing: [param by_type] {"move": 1.5, …}, others at [param other].
## Empty dictionary + 1.0 = back to normal.
func pace_by_beat(by_type: Dictionary, other: float) -> void:
	_beat_pace = by_type
	_other_pace = other
	pace(other)
	if race() != null and not race().director.beat_started.is_connected(_on_beat_pace):
		race().director.beat_started.connect(_on_beat_pace)


func _on_beat_pace(ev: Dictionary) -> void:
	pace(float(_beat_pace.get(str(ev.get("type", "")), _other_pace)))


## Middle of the start / finish line (world).
func finish_line_point() -> Vector2:
	var line: TrackLine = (board().track() as TrackModel).start_line()
	return (line.a + line.b) * 0.5


## True once car [param p] (as drawn) is past the start / finish line
## (within 3 spaces of it).
func past_finish_line(p: int) -> bool:
	var line: TrackLine = (board().track() as TrackModel).start_line()
	var d := car_point(p) - (line.a + line.b) * 0.5
	return d.length() < 3.0 * (line.a - line.b).length() and d.dot(line.forward) >= 0.0


## Director pacing (the player's speed setting, here per moment): > 1 faster.
func pace(value: float) -> void:
	if race() != null:
		race().director.pace = value
