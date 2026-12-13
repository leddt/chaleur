extends RefCounted
## Round boundaries: turn order, Adrenaline, end-of-round ranking, race end.

## With this many starting cars or more, the last two cars get Adrenaline.
const TWO_ADRENALINE_FROM := 5


## Starts the next round in the PLAN phase and emits `round_started`.
static func start_round(state: RaceState) -> void:
	state.round_number += 1
	state.phase = RacePhase.PLAN
	state.step = ""
	state.awaiting = false
	state.turn = null
	state.turn_index = 0
	state.turn_order = order_of(state)
	var n := 2 if state.started_count >= TWO_ADRENALINE_FROM else 1
	state.adrenaline = state.turn_order.slice(maxi(0, state.turn_order.size() - n))
	for p in state.players:
		p.planned = false
		p.plan_gear = 0
		p.plan_cards.clear()
	state.emit({"type": "round_started", "round": state.round_number, "order": state.turn_order.duplicate()})


## Racing players ordered front to back (progress desc, Race-Line spot first).
static func order_of(state: RaceState) -> Array[int]:
	var racing := state.racing()
	racing.sort_custom(_ahead)
	var out: Array[int] = []
	for p in racing:
		out.append(p.id)
	return out


## Ranks this round's finishers, moves them to the Hall of Fame, then either
## ends the race or starts the next round.
static func end_round(state: RaceState) -> void:
	var done: Array[PlayerState] = []
	for p in state.players:
		if p.finished and p.rank == 0:
			done.append(p)
	if not done.is_empty():
		done.sort_custom(_ahead)
		var ranks: Array[Dictionary] = []
		for p in done:
			state.hall_of_fame.append(p.id)
			p.rank = state.hall_of_fame.size()
			ranks.append({"p": p.id, "rank": p.rank})
		state.emit({"type": "ranks", "ranks": ranks})
	if state.racing().is_empty():
		state.phase = RacePhase.FINISHED
		state.turn = null
		state.step = ""
		state.awaiting = false
		state.emit({"type": "race_finished", "ranking": state.hall_of_fame.duplicate()})
		return
	start_round(state)


static func _ahead(a: PlayerState, b: PlayerState) -> bool:
	if a.progress != b.progress:
		return a.progress > b.progress
	if a.spot != b.spot:
		return a.spot < b.spot
	return a.id < b.id
