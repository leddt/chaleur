class_name CmdResult
extends RefCounted
## Outcome of `RaceEngine.submit` / `RaceEngine.check`.

var ok: bool = true
## Stable reason key when `ok` is false (see core/README.md, "Reason keys").
var reason: StringName = &""
var reason_args: Dictionary = {}
## Events produced by a successful `submit` (empty for `check` and failures).
var events: Array[Dictionary] = []


static func success(p_events: Array[Dictionary] = []) -> CmdResult:
	var r := CmdResult.new()
	r.events = p_events
	return r


static func fail(p_reason: StringName, p_args: Dictionary = {}) -> CmdResult:
	var r := CmdResult.new()
	r.ok = false
	r.reason = p_reason
	r.reason_args = p_args
	return r


## `{"ok": bool, "reason": String, ...reason_args}` as used inside `options()`.
func to_option(extra: Dictionary = {}) -> Dictionary:
	var d := {"ok": ok}
	if not ok:
		d["reason"] = String(reason)
		d.merge(reason_args)
	d.merge(extra)
	return d
