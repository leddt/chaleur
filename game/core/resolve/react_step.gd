extends RefCounted
## Step 5 — React: waits for React commands until `end_react`. Skipped when
## nothing is possible and nothing is mandatory.

const ReactCmds := preload("res://core/resolve/react_cmds.gd")


static func skip_reason(state: RaceState) -> String:
	if state.turn.cluttered:
		return "cluttered"
	if state.turn.mandatory_left().is_empty() and not ReactCmds.any_available(state):
		return "nothing_to_do"
	return ""


static func enter(_state: RaceState) -> bool:
	return false
