class_name StepTracker
extends PanelContainer
## The always-visible 9-step tracker of the top bar (DESIGN §5.2):
## "Manche 4 · Tour 2/3", the acting player, then
## 1 Rapport · 2 Cartes · 3 Révélation · … · 9 Pioche.
##
## [codeblock]
## tracker.set_round(4, 2, 3)
## tracker.set_plan_mode()                       # steps 1–2 active
## tracker.set_actor("Léa", Palette.player_color(0))
## tracker.set_steps([{"status": "done"}, {"status": "done"}, {"status": "active"},
##     {"status": "skipped", "reason": "Pas en queue de peloton"}, ...])
## tracker.set_step("SLIPSTREAM", "skipped", Txt.reason("no_car_ahead"))
## [/codeblock]
## The active step pulses; skipped steps are struck through with their reason
## as tooltip; done steps get a check. [member compact] shows only the active name.

const StepPill := preload("res://ui/kit/step_pill.gd")
## Compact bar: longer acting-player names end with "…" (race top bar fits 1280 px).
const COMPACT_NAME_CHARS := 7

## Show only numbers for non-active steps (narrow layouts).
@export var compact: bool = false:
	set(value):
		compact = value
		for pill: StepPill in _pills:
			pill.compact = value

var _round_label: Label
var _actor_box: HBoxContainer
var _actor_dot: ColorRect
var _actor_name: Label
var _pills: Array[StepPill] = []
var _pulse_tween: Tween
var _accent: Color = Look.MUSTARD


func _init() -> void:
	theme_type_variation = &"Glass"
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	add_child(row)
	_round_label = Label.new()
	_round_label.theme_type_variation = &"Heading"
	_round_label.add_theme_font_size_override(&"font_size", Look.FS_M)
	row.add_child(_round_label)
	_actor_box = HBoxContainer.new()
	_actor_box.add_theme_constant_override(&"separation", 6)
	_actor_dot = ColorRect.new()
	_actor_dot.custom_minimum_size = Vector2(6, 22)
	_actor_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_actor_box.add_child(_actor_dot)
	_actor_name = Label.new()
	_actor_name.add_theme_font_size_override(&"font_size", Look.FS_M)
	_actor_box.add_child(_actor_name)
	_actor_box.visible = false
	row.add_child(_actor_box)
	var sep := VSeparator.new()
	row.add_child(sep)
	var steps := HBoxContainer.new()
	steps.add_theme_constant_override(&"separation", 4)
	row.add_child(steps)
	for i in Txt.STEPS.size():
		if i > 0:
			steps.add_child(_connector())
		var pill := StepPill.new()
		pill.number = i + 1
		pill.label = Txt.step_name(Txt.STEPS[i])
		pill.mouse_filter = Control.MOUSE_FILTER_PASS
		pill.tooltip_text = "%s\n%s" % [Txt.step_title(Txt.STEPS[i]), Txt.step_description(Txt.STEPS[i])]
		steps.add_child(pill)
		_pills.append(pill)
	set_round(1, 1, 1)


## "Manche N · Tour L/T".
func set_round(round_number: int, lap: int, laps: int) -> void:
	_round_label.text = Txt.round_label(round_number, lap, laps)


## Shows the acting player (empty name hides it). The colour also tints the active step.
func set_actor(actor_name: String, color: Color = Look.MUSTARD) -> void:
	_actor_box.visible = actor_name != ""
	var short := compact and actor_name.length() > COMPACT_NAME_CHARS + 1
	_actor_name.text = actor_name.left(COMPACT_NAME_CHARS) + "…" if short else actor_name
	_actor_name.tooltip_text = actor_name if short else ""
	_actor_name.mouse_filter = Control.MOUSE_FILTER_PASS if short else Control.MOUSE_FILTER_IGNORE
	_actor_dot.color = color
	_accent = color
	for pill: StepPill in _pills:
		pill.accent = color


## Sets all 9 steps from [{status, reason}] (missing entries become pending).
func set_steps(states: Array) -> void:
	for i in _pills.size():
		var st: Dictionary = states[i] if i < states.size() and states[i] is Dictionary else {}
		_apply(i, str(st.get("status", "pending")), str(st.get("reason", "")))
	_restart_pulse()


## Sets one step by key (Txt.STEPS / RaceStep string) or 1-based number.
func set_step(step: Variant, status: String, reason: String = "") -> void:
	var n := Txt.step_number(step)
	if n == 0:
		return
	_apply(n - 1, status, reason)
	_restart_pulse()


## Planning phase: steps 1–2 active (simultaneous, secret), the rest pending.
func set_plan_mode() -> void:
	set_actor("")
	var states: Array = []
	for i in _pills.size():
		states.append({"status": "active" if i < 2 else "pending"})
	set_steps(states)


## Status string of step [param index] (0-based), for tests and widgets.
func step_status(index: int) -> String:
	return _pills[index].status


func _apply(i: int, status: String, reason: String) -> void:
	var pill := _pills[i]
	pill.status = status
	var key := Txt.STEPS[i]
	var head := Txt.step_title(key)
	if status == "skipped":
		pill.tooltip_text = Txt.step_skipped_tooltip(key, reason)
	else:
		pill.tooltip_text = "%s\n%s" % [head, Txt.step_description(key)]


func _connector() -> Control:
	var line := ColorRect.new()
	line.color = Look.LINE_SOFT
	line.custom_minimum_size = Vector2(8, 2)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _ready() -> void:
	_restart_pulse()


func _restart_pulse() -> void:
	if _pulse_tween != null:
		_pulse_tween.kill()
	if not is_inside_tree():
		return
	_pulse_tween = create_tween().set_loops()
	_pulse_tween.tween_method(_set_pulse, 0.0, 1.0, 0.9).set_trans(Tween.TRANS_SINE)
	_pulse_tween.tween_method(_set_pulse, 1.0, 0.0, 0.9).set_trans(Tween.TRANS_SINE)


func _set_pulse(value: float) -> void:
	for pill: StepPill in _pills:
		if pill.status == "active":
			pill.pulse = value
