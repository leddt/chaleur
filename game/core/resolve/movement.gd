extends RefCounted
## Car movement: landing spots, blocking, corner-line bookkeeping, move events.

## `landing` floor meaning "search backwards without limit" (spin-out).
const NO_FLOOR := -1_000_000_000


## Spots of the space under `progress` taken by other cars on the board.
static func taken_spots(state: RaceState, mover: PlayerState, progress: int) -> Array[int]:
	var space := state.track.space_of(progress)
	var out: Array[int] = []
	for other in state.on_board():
		if other.id != mover.id and state.track.space_of(other.progress) == space:
			out.append(other.spot)
	return out


## Free spot closest to the Race Line at `progress`, or -1 if the space is full.
static func free_spot(state: RaceState, mover: PlayerState, progress: int) -> int:
	var taken := taken_spots(state, mover, progress)
	for s in state.track.spot_count(state.track.space_of(progress)):
		if not s in taken:
			return s
	return -1


## First free position at `target` or behind it (never behind `floor_progress`,
## where the mover's own spot is always available). `{"progress", "spot"}`.
static func landing(state: RaceState, mover: PlayerState, target: int, floor_progress: int) -> Dictionary:
	var at := target
	while at > floor_progress:
		var s := free_spot(state, mover, at)
		if s >= 0:
			return {"progress": at, "spot": s}
		at -= 1
	var fs := free_spot(state, mover, floor_progress)
	return {"progress": floor_progress, "spot": fs if fs >= 0 else mover.spot}


## Moves the car `distance` spaces forward with blocking. Records Corner Lines
## actually crossed in the active turn. Emits `blocked`, `move`, `lap`.
static func advance(state: RaceState, p: PlayerState, distance: int, cause: String) -> void:
	if distance <= 0:
		return
	var from := p.progress
	var to := landing(state, p, from + distance, from)
	if int(to["progress"]) != from + distance:
		state.emit({
			"type": "blocked", "p": p.id,
			"wanted": {"progress": from + distance, "spot": 0}, "landed": to.duplicate(),
		})
	_record_crossings(state, p, from, int(to["progress"]))
	_place(state, p, to, cause)


## Moves the car back to the first free position at or behind `target`
## (spin-out). Emits `move` and possibly `lap`.
static func move_back(state: RaceState, p: PlayerState, target: int, cause: String) -> void:
	var to := landing(state, p, target, NO_FLOOR)
	_place(state, p, to, cause)


static func _record_crossings(state: RaceState, p: PlayerState, from: int, to: int) -> void:
	if state.turn == null or state.turn.player != p.id:
		return
	for c in state.track.corner_between(from, to):
		var k := int(c["progress"])
		var known := state.turn.crossings.any(func(x: Dictionary) -> bool: return int(x["progress"]) == k)
		if not known:
			state.turn.crossings.append({"corner_number": (c["corner"] as CornerDef).number, "progress": k})


static func _place(state: RaceState, p: PlayerState, to: Dictionary, cause: String) -> void:
	var from := p.position()
	p.progress = int(to["progress"])
	p.spot = int(to["spot"])
	if from == p.position():
		return
	var path: Array[int] = []
	var step := 1 if p.progress >= int(from["progress"]) else -1
	var at := int(from["progress"])
	while at != p.progress:
		at += step
		path.append(at)
	state.emit({"type": "move", "p": p.id, "from": from, "to": p.position(), "path": path, "cause": cause})
	var old_lap := state.track.lap_of(int(from["progress"]))
	var new_lap := state.track.lap_of(p.progress)
	if new_lap != old_lap and new_lap <= state.track.laps:
		state.emit({"type": "lap", "p": p.id, "lap": new_lap})
