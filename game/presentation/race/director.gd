extends Node
## Race director (DESIGN §5.3): a queue of engine events played as awaitable
## beats. Each event type maps to a `beat_<type>(ev)` method of the beats
## object (board animation + caption + Sfx + HUD update). Input is locked
## while it plays; `skip()` fast-forwards and stays on (sticky, across bot
## commands) until `stop_skipping()` (a local human is asked); `held`
## stops between beats (pause menu) without breaking a beat in progress.
## `drained` fires once the queue is empty (the screen then applies the
## snapshot and pumps bots / asks the local human).

signal drained
signal busy_changed(busy: bool)
signal beat_started(ev: Dictionary)

## Object implementing `beat_<type>(ev: Dictionary)` (may be coroutines).
var beats: Object
## Pacing multiplier on top of Settings.anim_speed (demo: 1.6); 0 = instant.
var pace := 1.0
## Hold between beats (pause menu open).
var held := false

var _queue: Array[Dictionary] = []
var _running := false
var _skipping := false
var _sticky := false


## Method name of the beat for an event type.
static func method_for(type: String) -> StringName:
	return StringName("beat_" + type)


## Appends events and starts playing (next frame) if idle.
func enqueue(events: Array) -> void:
	for ev: Variant in events:
		if ev is Dictionary:
			_queue.append(ev)
	if not _running and not _queue.is_empty():
		_running = true
		busy_changed.emit(true)
		_run.call_deferred()


func is_busy() -> bool:
	return _running


func pending() -> int:
	return _queue.size()


## Fast-forwards every beat (no animation), this queue and the next ones,
## until [method stop_skipping].
func skip() -> void:
	_skipping = true
	_sticky = true


## Ends a skip: the current queue still finishes instantly, later ones animate.
func stop_skipping() -> void:
	_sticky = false
	if not _running:
		_skipping = false


func is_skipping() -> bool:
	return _skipping


## True when beats must not animate (instant setting, pace 0 or skipping).
func instant() -> bool:
	return _skipping or pace <= 0.0 or _anim_speed() <= 0.0


## Scaled duration of a beat pause.
func seconds(base: float) -> float:
	if instant():
		return 0.0
	return base / (_anim_speed() * pace)


## Awaitable pause scaled by the pacing (returns at once when instant).
func wait(base: float) -> void:
	var t := seconds(base)
	if t > 0.0 and is_inside_tree():
		await get_tree().create_timer(t).timeout


## Board time scale matching the pacing (0 = instant).
func board_scale() -> float:
	return 0.0 if instant() else 1.0 / (_anim_speed() * pace)


func _run() -> void:
	while not _queue.is_empty():
		while held and is_inside_tree():
			await get_tree().process_frame
		var ev: Dictionary = _queue.pop_front()
		beat_started.emit(ev)
		var m := method_for(str(ev.get("type", "")))
		if beats != null and beats.has_method(m):
			await beats.call(m, ev)
		elif beats != null and beats.has_method(&"beat_unknown"):
			await beats.call(&"beat_unknown", ev)
	_running = false
	_skipping = _sticky
	busy_changed.emit(false)
	drained.emit()


func _anim_speed() -> float:
	var settings := get_node_or_null(^"/root/Settings") if is_inside_tree() else null
	if settings == null:
		return 1.0
	return float(settings.get(&"anim_speed"))
