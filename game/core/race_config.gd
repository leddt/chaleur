class_name RaceConfig
extends RefCounted
## Race setup options. Serializable with `to_dict` / `from_dict`.

const MAX_PLAYERS := 6
const MAX_HANDICAP := 2

## `[{"name": String, "handicap": int (0..2, Heat removed from the Engine)}]`.
var players: Array[Dictionary] = []
## Laps to race; 0 = use the track's own `laps`.
var laps: int = 0
@warning_ignore("shadowed_global_identifier")
var seed: int = 1
## Garage module options.
var garage: Dictionary = {"enabled": false, "regular": true, "advanced": false, "quick_start": false}


## Convenience constructor: one entry per name, no handicap.
static func make(names: Array, p_laps: int = 0, p_seed: int = 1) -> RaceConfig:
	var c := RaceConfig.new()
	for n: Variant in names:
		c.players.append({"name": str(n), "handicap": 0})
	c.laps = p_laps
	c.seed = p_seed
	return c


func player_count() -> int:
	return players.size()


func handicap_of(player: int) -> int:
	return clampi(int(players[player].get("handicap", 0)), 0, MAX_HANDICAP)


func garage_enabled() -> bool:
	return bool(garage.get("enabled", false))


func to_dict() -> Dictionary:
	return {"players": players.duplicate(true), "laps": laps, "seed": seed, "garage": garage.duplicate()}


static func from_dict(d: Dictionary) -> RaceConfig:
	var c := RaceConfig.new()
	for p: Variant in d.get("players", []):
		var pd: Dictionary = p
		c.players.append({"name": str(pd.get("name", "")), "handicap": int(pd.get("handicap", 0))})
	c.laps = int(d.get("laps", 0))
	c.seed = int(d.get("seed", 1))
	var g: Dictionary = d.get("garage", {})
	c.garage = {
		"enabled": bool(g.get("enabled", false)),
		"regular": bool(g.get("regular", true)),
		"advanced": bool(g.get("advanced", false)),
		"quick_start": bool(g.get("quick_start", false)),
	}
	return c
