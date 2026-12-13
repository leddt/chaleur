extends RefCounted
## Picks the race music context (audio/README.md): race_calm while planning,
## race_tense when the active car is close to a corner or the race is tight,
## final_lap once the leader is on the last lap, podium at the end.

const CORNER_WINDOW := 4 ## spaces before a corner line that feel "tense"
const CLOSE_GAP := 1 ## leader gap (spaces) that counts as a close race


## [param corners]: corner ids (space before each line); [param space_count]: track spaces.
static func context(vm: RefCounted, corners: Array, space_count: int) -> StringName:
	var phase := str(vm.get(&"phase"))
	if phase == RacePhase.FINISHED:
		return &"podium"
	var laps := int(vm.get(&"laps"))
	if laps > 0 and int(vm.call(&"leader_lap")) >= laps and laps > 1:
		return &"final_lap"
	if phase != RacePhase.RESOLVE:
		return &"race_calm"
	var active := int(vm.get(&"active"))
	if active >= 0 and near_corner(int((vm.call(&"player", active) as Dictionary).get("progress", 0)), corners, space_count):
		return &"race_tense"
	if is_close(vm):
		return &"race_tense"
	return &"race_calm"


## True when [param progress] is within CORNER_WINDOW spaces before a corner line.
static func near_corner(progress: int, corners: Array, space_count: int) -> bool:
	if space_count <= 0 or progress < 0:
		return false
	var space := posmod(progress, space_count)
	for c: Variant in corners:
		var ahead := posmod(int(c) - space, space_count)
		if ahead <= CORNER_WINDOW:
			return true
	return false


## True when the two leading cars still racing are at most CLOSE_GAP spaces apart.
static func is_close(vm: RefCounted) -> bool:
	var order: Array[int] = vm.call(&"race_order")
	var racing: Array[int] = []
	for p in order:
		if not bool((vm.call(&"player", p) as Dictionary).get("finished", false)):
			racing.append(p)
	if racing.size() < 2:
		return false
	var a := int((vm.call(&"player", racing[0]) as Dictionary).get("progress", 0))
	var b := int((vm.call(&"player", racing[1]) as Dictionary).get("progress", 0))
	return a - b <= CLOSE_GAP
