extends RefCounted
## Step 4 — Adrenaline: the last car (last two with 5+ starters) gains +1 Speed
## and +1 Cooldown for React. The grant itself is set up at turn start.


static func skip_reason(state: RaceState) -> String:
	if state.turn.cluttered:
		return "cluttered"
	if not state.turn.adrenaline:
		return "not_last"
	return ""


static func enter(_state: RaceState) -> bool:
	return true
