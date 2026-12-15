extends RefCounted
## Model of the 9-step tracker (DESIGN §5.2), fed by engine `step` events.
## States are {status: pending/active/done/skipped, reason: French short text}.
## Garage sub-steps (REVEAL_COSTS / REVEAL_CHOICE) keep step 3 active.

var states: Array[Dictionary] = []


func _init() -> void:
	reset_plan()


## Planning: steps 1–2 active (secret, simultaneous), the rest pending.
func reset_plan() -> void:
	states.clear()
	for i in Txt.STEPS.size():
		states.append({"status": "active" if i < 2 else "pending", "reason": ""})


## Start of a turn: steps 1–2 done (plans revealed), 3–9 pending.
func reset_turn() -> void:
	states.clear()
	for i in Txt.STEPS.size():
		states.append({"status": "done" if i < 2 else "pending", "reason": ""})


## Applies a `step` event. Returns the 0-based index changed (-1 if ignored).
func apply(ev: Dictionary) -> int:
	var raw := str(ev.get("step", ""))
	var n := Txt.step_number(raw)
	if n <= 0:
		return -1
	var status := str(ev.get("status", "active"))
	if raw.begins_with("REVEAL_"):
		status = "active"  # a settled sub-step does not end the reveal
	var reason := ""
	if status == "skipped":
		reason = Txt.step_skip_reason(raw, str(ev.get("reason", "")))
	states[n - 1] = {"status": status, "reason": reason}
	return n - 1


## Engine key of the active step ("" if none).
func active_key() -> String:
	for i in states.size():
		if states[i]["status"] == "active":
			return Txt.STEPS[i]
	return ""


func status_of(index: int) -> String:
	return str(states[index]["status"])
