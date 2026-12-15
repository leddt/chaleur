extends RefCounted
## Public race state as the HUD shows it *during* playback: loaded from a
## snapshot, then advanced event by event by the director so widgets never
## show the future (the engine state is already final when events arrive).

var players: Array[Dictionary] = []
var round_number := 1
var laps := 1
var active := -1
var phase := ""
var turn_order: Array[int] = []

const _PLAYER_EVENTS: Array[String] = [
	"plan_submitted", "plan_withdrawn", "move", "heat_paid", "cooldown", "gear_set", "lap", "spin_out",
	"discard", "draw", "finish_crossed",
]


## Resets everything from a (public) snapshot.
func load_snapshot(snap: Dictionary) -> void:
	players.clear()
	for pl: Dictionary in snap.get("players", []):
		players.append({
			"gear": int(pl.get("gear", 1)), "engine": int(pl.get("engine", 0)), "lap": int(pl.get("lap", 1)),
			"hand": int(pl.get("hand_count", 0)), "deck": int(pl.get("deck_count", 0)),
			"discard": int(pl.get("discard_count", 0)), "progress": int(pl.get("progress", 0)),
			"spot": int(pl.get("spot", 0)), "finished": bool(pl.get("finished", false)),
			"rank": int(pl.get("rank", 0)), "planned": bool(pl.get("planned", false)),
			"on_board": bool(pl.get("on_board", true)),
		})
	round_number = int(snap.get("round", 1))
	phase = str(snap.get("phase", ""))
	active = int(snap.get("active", -1))
	var track: Dictionary = snap.get("track", {})
	var cfg: Dictionary = snap.get("config", {})
	laps = int(cfg.get("laps", 0))
	if laps <= 0:
		laps = int(track.get("laps", 1))
	turn_order.assign(snap.get("turn_order", []))


func player(p: int) -> Dictionary:
	return players[p] if p >= 0 and p < players.size() else {}


func count() -> int:
	return players.size()


## Advances the model by one event.
func apply(ev: Dictionary) -> void:
	var p := int(ev.get("p", -1))
	var pl := player(p)
	var type := str(ev.get("type", ""))
	if pl.is_empty() and type in _PLAYER_EVENTS:
		return
	match type:
		"round_started":
			round_number = int(ev.get("round", round_number))
			phase = RacePhase.PLAN
			active = -1
			for x in players:
				x["planned"] = false
		"plan_submitted":
			pl["planned"] = true
		"plan_withdrawn":
			pl["planned"] = false
		"plans_revealed":
			phase = RacePhase.RESOLVE
			var gears: Dictionary = ev.get("gears", {})
			for k: Variant in gears.keys():
				var q := player(int(k))
				if not q.is_empty():
					q["gear"] = int((gears[k] as Dictionary).get("to", q["gear"]))
			turn_order.assign(ev.get("order", turn_order))
		"turn_started":
			active = p
		"move":
			var to: Dictionary = ev.get("to", {})
			pl["progress"] = int(to.get("progress", pl.get("progress", 0)))
			pl["spot"] = int(to.get("spot", pl.get("spot", 0)))
		"heat_paid":
			pl["engine"] = maxi(0, int(pl["engine"]) - int(ev.get("amount", 0)))
			pl["discard"] = int(pl["discard"]) + int(ev.get("amount", 0))
		"cooldown":
			pl["engine"] = int(pl["engine"]) + int(ev.get("amount", 1))
			pl["hand"] = maxi(0, int(pl["hand"]) - int(ev.get("amount", 1)))
		"gear_set":
			pl["gear"] = int(ev.get("gear", 1))
		"lap":
			pl["lap"] = int(ev.get("lap", pl.get("lap", 1)))
		"spin_out":
			pl["hand"] = int(pl["hand"]) + int(ev.get("stress", 0))
		"discard":
			var n := (ev.get("cards", []) as Array).size()
			if str(ev.get("cause", "")) == "discard":
				pl["hand"] = maxi(0, int(pl["hand"]) - n)
			pl["discard"] = int(pl["discard"]) + n
		"draw":
			var n := int(ev.get("count", 0))
			pl["hand"] = int(pl["hand"]) + n
			pl["deck"] = maxi(0, int(pl["deck"]) - n)
		"finish_crossed":
			pl["finished"] = true
		"ranks":
			for r: Dictionary in ev.get("ranks", []):
				var q := player(int(r.get("p", -1)))
				if not q.is_empty():
					q["rank"] = int(r.get("rank", 0))
					q["finished"] = true
					q["on_board"] = false
		"race_finished":
			phase = RacePhase.FINISHED
			active = -1


## Player ids in race order: ranked finishers first, then by progress, Race Line first.
func race_order() -> Array[int]:
	var ids: Array[int] = []
	for i in players.size():
		ids.append(i)
	ids.sort_custom(func(a: int, b: int) -> bool:
		var pa := players[a]
		var pb := players[b]
		var ra := int(pa["rank"])
		var rb := int(pb["rank"])
		if ra > 0 or rb > 0:
			if ra > 0 and rb > 0:
				return ra < rb
			return ra > 0
		if int(pa["progress"]) != int(pb["progress"]):
			return int(pa["progress"]) > int(pb["progress"])
		if int(pa["spot"]) != int(pb["spot"]):
			return int(pa["spot"]) < int(pb["spot"])
		return a < b)
	return ids


## Highest lap among cars still racing.
func leader_lap() -> int:
	var best := 1
	for x in players:
		best = maxi(best, int(x["lap"]))
	return best
