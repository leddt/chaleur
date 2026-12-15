class_name RaceTrack
extends RefCounted
## Rules view of a track. Progress is an absolute space counter: the starting
## grid is at progress -1, -2, …; the start/finish line lies between progress
## -1 and 0 (and between `k * space_count - 1` and `k * space_count`); the race
## is finished on reaching `finish_progress()`.

const DEFAULT_SPOTS := 2

var id: String = ""
var name: String = ""
var space_count: int = 0
## Spots per space (index = space). Spot 0 is on the Race Line.
var spots: PackedInt32Array = PackedInt32Array()
## Sorted by `number` (lap order).
var corners: Array[CornerDef] = []
var laps: int = 1
var start_heat: int = 6
var start_stress: int = 3
## Cars per grid row behind the start line.
var grid_per_space: int = 2


## Test/utility track: `corners` is an Array of `[id, limit]` pairs.
static func simple(p_space_count: int, p_corners: Array, p_laps: int = 1) -> RaceTrack:
	var t := RaceTrack.new()
	t.id = "simple_%d" % p_space_count
	t.name = t.id
	t.space_count = p_space_count
	t.laps = p_laps
	t.spots.resize(p_space_count)
	t.spots.fill(DEFAULT_SPOTS)
	for pair: Variant in p_corners:
		var a: Array = pair
		t.corners.append(CornerDef.make(int(a[0]), 0, int(a[1])))
	t.renumber_corners()
	return t


## Sorts corners by line position and assigns `number` 1..N in lap order.
func renumber_corners() -> void:
	corners.sort_custom(func(a: CornerDef, b: CornerDef) -> bool: return a.id < b.id)
	for i in corners.size():
		corners[i].number = i + 1


func space_of(progress: int) -> int:
	return posmod(progress, space_count)


## 1-based lap the car is on at `progress` (grid counts as lap 1).
func lap_of(progress: int) -> int:
	return maxi(1, floori(float(progress) / space_count) + 1)


func finish_progress() -> int:
	return laps * space_count


func spot_count(space: int) -> int:
	if space < 0 or space >= spots.size():
		return DEFAULT_SPOTS
	return spots[space]


## Grid position of the n-th car (0 = pole): `{"progress", "spot"}`.
func grid_position(index: int) -> Dictionary:
	return {"progress": -1 - floori(float(index) / grid_per_space), "spot": index % grid_per_space}


## Corner lines crossed when moving from `from_progress` to `to_progress`
## (forward only): `[{"corner": CornerDef, "progress": k}]` in crossing order,
## where `k` is the progress of the space just before the line.
func corner_between(from_progress: int, to_progress: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in range(from_progress, to_progress):
		var c := corner_at(space_of(k))
		if c != null:
			out.append({"corner": c, "progress": k})
	return out


## Corner whose line follows `space`, or null.
func corner_at(space: int) -> CornerDef:
	for c in corners:
		if c.id == space:
			return c
	return null


func corner_by_number(number: int) -> CornerDef:
	for c in corners:
		if c.number == number:
			return c
	return null


func to_dict() -> Dictionary:
	var cs: Array[Dictionary] = []
	for c in corners:
		cs.append(c.to_dict())
	return {
		"id": id, "name": name, "space_count": space_count, "spots": Array(spots),
		"corners": cs, "laps": laps, "start_heat": start_heat, "start_stress": start_stress,
		"grid_per_space": grid_per_space,
	}


static func from_dict(d: Dictionary) -> RaceTrack:
	var t := RaceTrack.new()
	t.id = str(d.get("id", ""))
	t.name = str(d.get("name", ""))
	t.space_count = int(d.get("space_count", 0))
	for s: Variant in d.get("spots", []):
		t.spots.append(int(s))
	for c: Variant in d.get("corners", []):
		t.corners.append(CornerDef.from_dict(c))
	t.laps = int(d.get("laps", 1))
	t.start_heat = int(d.get("start_heat", 6))
	t.start_stress = int(d.get("start_stress", 3))
	t.grid_per_space = int(d.get("grid_per_space", 2))
	return t


func duplicate_track() -> RaceTrack:
	return RaceTrack.from_dict(to_dict())
