extends RefCounted
## What a bot may know when it decides: its `options()`, its own redacted
## snapshot and `preview_move()` forecasts. Never reads `RaceEngine.state`.

const Profile := preload("res://core/bot/bot_profile.gd")

## Corners considered when weighing Heat scarcity (a longer horizon is noise:
## Heat comes back through cooldowns).
const SCARCITY_HORIZON := 6
const MIN_SCARCITY := 0.4
const MAX_SCARCITY := 2.0
## Heat value once no corner is left before the finish line.
const LAST_STRETCH_HEAT_VALUE := 0.05

## Only used for `preview_move()` (options and snapshot are read once here).
var engine: RaceEngine
var player: int
var profile: Profile
var options: Dictionary
var snapshot: Dictionary
## Public entry of this player in `snapshot.players`.
var me: Dictionary
## `snapshot.me` (own hand, play area, discard, plan).
var mine: Dictionary
var space_count: int
var finish_progress: int
## Track corners `[{"id", "number", "limit"}]` sorted by line position.
var corners: Array = []
## Corners ahead within the scarcity horizon.
var _corners_left: int = 0


func _init(p_engine: RaceEngine, p_player: int, p_profile: Profile) -> void:
	engine = p_engine
	player = p_player
	profile = p_profile
	options = engine.options(player)
	snapshot = engine.snapshot(player)
	me = snapshot["players"][player]
	mine = snapshot.get("me", {})
	var track: Dictionary = snapshot["track"]
	space_count = int(track["space_count"])
	finish_progress = space_count * int(track["laps"])
	corners = (track["corners"] as Array).duplicate()
	corners.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["id"]) < int(b["id"]))
	_corners_left = corners_ahead(progress(), SCARCITY_HORIZON).size()


func progress() -> int:
	return int(me["progress"])


func gear() -> int:
	return int(me["gear"])


## Heat cards in the Engine.
func engine_heat() -> int:
	return int(me["engine"])


func hand() -> Array:
	return mine.get("hand", [])


## Own discard pile, bottom first.
func discard_pile() -> Array:
	return mine.get("discard", [])


func has_adrenaline() -> bool:
	return player in (snapshot["adrenaline"] as Array)


## Card of the own hand with id `id` (empty if absent).
func hand_card(id: String) -> Dictionary:
	for c: Dictionary in hand():
		if c["id"] == id:
			return c
	return {}


## Corner lines from `from_progress` (inclusive) up to the finish line:
## `[{"progress": k, "limit": int, "distance": k - from_progress + 1}]` where
## `distance` is the move needed to cross the line.
func corners_ahead(from_progress: int, max_count: int = 1000) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if corners.is_empty():
		return out
	var lap_start := floori(float(from_progress) / space_count) * space_count
	while out.size() < max_count and lap_start < finish_progress:
		for c: Dictionary in corners:
			var k := lap_start + int(c["id"])
			if k >= from_progress and k < finish_progress:
				out.append({"progress": k, "limit": int(c["limit"]), "distance": k - from_progress + 1})
				if out.size() >= max_count:
					break
		lap_start += space_count
	return out


## Plan-time forecast of moving `distance` spaces at Speed `distance` from the
## current position, in the `preview_move()` shape. Other cars are ignored:
## those ahead usually move first, so a blocked preview would hide corners.
func forecast(distance: int) -> Dictionary:
	var from := progress()
	var to := from + distance
	var crossed: Array[Dictionary] = []
	for c in corners_ahead(from):
		if int(c["progress"]) >= to:
			break
		crossed.append({"limit": c["limit"], "speed": distance})
	return {"from": {"progress": from}, "to": {"progress": to}, "corners": crossed, "finish": to >= finish_progress}


## Worth in spaces of the `index`-th Heat card of the Engine (0 = the
## last one left), from the current position: the fewer cards, the more each
## is worth.
func heat_value(index: int) -> float:
	if _corners_left == 0:
		return LAST_STRETCH_HEAT_VALUE
	var scarcity := clampf(float(_corners_left + 1) / float(index + 1), MIN_SCARCITY, MAX_SCARCITY)
	return profile.heat_value * scarcity


## Worth in spaces of an Engine holding `heat` cards.
func engine_worth(heat: int) -> float:
	var total := 0.0
	for i in heat:
		total += heat_value(i)
	return total
