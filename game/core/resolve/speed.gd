extends RefCounted
## Speed bookkeeping shared by the steps that add Speed (reveal, React actions,
## Garage symbols).


## Printed Speed of a card in the play area: its single value, the value chosen
## for a multi-speed upgrade, or -1 when it has none (yet).
static func card_value(state: RaceState, card_id: String) -> int:
	var fixed := state.def_of(card_id).fixed_speed()
	if fixed >= 0:
		return fixed
	return int(state.turn.chosen_speeds.get(card_id, -1))


## Emits `speed_total` with the current corner-check Speed and its parts.
static func emit_total(state: RaceState, p: PlayerState) -> void:
	state.emit({
		"type": "speed_total", "p": p.id, "speed": state.turn.speed(),
		"parts": state.turn.speed_parts.duplicate(true),
	})
