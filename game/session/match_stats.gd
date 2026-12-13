extends RefCounted
## Per-player race statistics accumulated from (public) engine events, for the
## results screen. Every counted event is public, so a remote client computes
## the same numbers as the host. JSON-safe with `to_dict` / `from_dict`.

## Stat keys, in display order (labels: Txt.UI.stat_label(key)).
const KEYS: Array[String] = [
	"heat_paid", "heat_corner", "heat_shift", "heat_boost", "heat_upgrade", "cooldowns",
	"spin_outs", "stress_taken", "slipstreams", "boosts", "adrenaline", "max_speed",
	"corners_passed", "corners_clean", "blocked", "spaces", "symbols_used",
]

const _HEAT_BY_CAUSE := {
	"corner": "heat_corner", "shift": "heat_shift", "boost": "heat_boost", "upgrade": "heat_upgrade",
}

var _players: Array[Dictionary] = []


func _init(player_count: int = 0) -> void:
	for i in player_count:
		_players.append(_blank())


func player_count() -> int:
	return _players.size()


## Stats of [param p]: every key of [constant KEYS] → int (a copy).
func of(p: int) -> Dictionary:
	return _players[p].duplicate() if p >= 0 and p < _players.size() else _blank()


## Stats of every player, indexed by player id (copies).
func all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in _players:
		out.append(d.duplicate())
	return out


func add_events(events: Array) -> void:
	for ev: Variant in events:
		if ev is Dictionary:
			add_event(ev)


func add_event(ev: Dictionary) -> void:
	var p := int(ev.get("p", -1))
	if p < 0 or p >= _players.size():
		return
	var s := _players[p]
	match str(ev.get("type", "")):
		"heat_paid":
			var amount := int(ev.get("amount", 0))
			s["heat_paid"] += amount
			var key: String = _HEAT_BY_CAUSE.get(str(ev.get("cause", "")), "")
			if key != "":
				s[key] += amount
			if str(ev.get("cause", "")) == "boost":
				s["boosts"] += 1
		"cooldown":
			s["cooldowns"] += int(ev.get("amount", 1))
		"spin_out":
			s["spin_outs"] += 1
			s["stress_taken"] += int(ev.get("stress", 0))
		"slipstream":
			if bool(ev.get("used", false)):
				s["slipstreams"] += 1
		"adrenaline_used":
			s["adrenaline"] += 1
		"speed_total":
			s["max_speed"] = maxi(int(s["max_speed"]), int(ev.get("speed", 0)))
		"corner":
			if bool(ev.get("ok", false)):
				s["corners_passed"] += 1
				if int(ev.get("heat_paid", 0)) == 0:
					s["corners_clean"] += 1
		"blocked":
			s["blocked"] += 1
		"move":
			if str(ev.get("cause", "")) != "spin_out":
				var from: Dictionary = ev.get("from", {})
				var to: Dictionary = ev.get("to", {})
				s["spaces"] += maxi(0, int(to.get("progress", 0)) - int(from.get("progress", 0)))
		"symbol_used", "cost_paid":
			s["symbols_used"] += 1


func to_dict() -> Dictionary:
	return {"players": all()}


## Replaces the stats with a `to_dict` result (save/resume).
func load_dict(d: Dictionary) -> void:
	_players.clear()
	for item: Variant in d.get("players", []):
		var clean := _blank()
		if item is Dictionary:
			for key in KEYS:
				clean[key] = int((item as Dictionary).get(key, 0))
		_players.append(clean)


static func _blank() -> Dictionary:
	var d := {}
	for key in KEYS:
		d[key] = 0
	return d
