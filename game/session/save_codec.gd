extends RefCounted
## Save file contents (session/README.md "Save format") and the public card
## registry fed from events. Stateless helpers.

const MatchStats := preload("res://session/match_stats.gd")

## Journal events kept in a save (the journal drawer shows the recent past).
const JOURNAL_TAIL := 400

## Event keys that carry cards (single dict or list), for the card registry.
const _CARD_KEYS: Array[String] = [
	"cards", "card", "result", "discarded", "results", "replacement", "market", "drafted",
]


## [param track_doc]: the player track's document ({} for built-in tracks),
## embedded so the race resumes on the same geometry.
static func encode(snapshot: Dictionary, track_id: String, seats: Array[SeatInfo],
		stats: MatchStats, journal: Array[Dictionary], track_doc: Dictionary = {}) -> Dictionary:
	if snapshot.is_empty():
		return {}
	var start := maxi(0, journal.size() - JOURNAL_TAIL)
	var out := {
		"track_id": track_id,
		"seats": SeatInfo.list_to_dicts(seats),
		"snapshot": snapshot,
		"stats": stats.to_dict(),
		"journal": journal.slice(start),
		"saved_at": int(Time.get_unix_time_from_system()),
	}
	if not track_doc.is_empty():
		out["track_doc"] = track_doc
	return out


## {engine: RaceEngine, track_id, track_doc ({} if none), seats: Array[SeatInfo],
## stats: MatchStats, journal: Array[Dictionary]} or {} if [param data] is not a usable save.
static func decode(data: Dictionary) -> Dictionary:
	var snap: Variant = data.get("snapshot")
	var seat_list: Variant = data.get("seats")
	if not snap is Dictionary or not seat_list is Array or str(data.get("track_id", "")) == "":
		return {}
	var engine := RaceEngine.from_snapshot(snap)
	if engine == null:
		return {}
	var seats := SeatInfo.list_from_dicts(seat_list)
	if seats.size() != engine.state.players.size():
		return {}
	var stats := MatchStats.new(seats.size())
	var stats_d: Variant = data.get("stats")
	if stats_d is Dictionary:
		stats.load_dict(stats_d)
	if stats.player_count() != seats.size():
		stats = MatchStats.new(seats.size())
	var journal: Array[Dictionary] = []
	var saved_journal: Variant = data.get("journal", [])
	if saved_journal is Array:
		for ev: Variant in saved_journal:
			if ev is Dictionary:
				journal.append(_ints_back(ev))
	var track_doc: Variant = data.get("track_doc", {})
	return {"engine": engine, "track_id": str(data["track_id"]),
			"track_doc": track_doc if track_doc is Dictionary else {},
			"seats": seats, "stats": stats, "journal": journal}


## Menu summary of a save: {track_id, track_name, track_builtin, names, round,
## phase, saved_at}, {} if none. track_name: the embedded player track's
## name, else the library's, else the id.
static func summary(data: Dictionary) -> Dictionary:
	var snap: Variant = data.get("snapshot")
	if not snap is Dictionary:
		return {}
	var names: Array[String] = []
	for s in SeatInfo.list_from_dicts(data.get("seats", [])):
		names.append(s.name)
	var track_id := str(data.get("track_id", ""))
	return {
		"track_id": track_id, "track_name": _track_name(track_id, data.get("track_doc")),
		"track_builtin": not TrackLibrary.is_user_id(track_id), "names": names,
		"round": int((snap as Dictionary).get("round", 0)), "phase": str((snap as Dictionary).get("phase", "")),
		"saved_at": int(data.get("saved_at", 0)),
	}


static func _track_name(track_id: String, track_doc: Variant) -> String:
	if track_doc is Dictionary and str((track_doc as Dictionary).get("name", "")).strip_edges() != "":
		return str(track_doc["name"]).strip_edges()
	var found := TrackLibrary.info(track_id)
	return found.name if found != null else track_id


## Adds every full card dict (with "id") found in [param events] to [param registry].
static func remember_cards(registry: Dictionary, events: Array[Dictionary]) -> void:
	for ev in events:
		for key in _CARD_KEYS:
			_remember(registry, ev.get(key))


static func _remember(registry: Dictionary, value: Variant) -> void:
	if value is Dictionary:
		var card: Dictionary = value
		if card.has("id") and card.has("def"):
			registry[str(card["id"])] = card
	elif value is Array:
		for item: Variant in value:
			_remember(registry, item)


## JSON turns ints into floats; journal events are displayed only, but keep
## whole numbers as ints so Txt formatting ("%d") and comparisons stay exact.
static func _ints_back(value: Variant) -> Variant:
	if value is float and is_equal_approx(value, roundf(value)):
		return int(value)
	if value is Dictionary:
		var out := {}
		for k: Variant in value:
			out[k] = _ints_back(value[k])
		return out
	if value is Array:
		var arr := []
		for item: Variant in value:
			arr.append(_ints_back(item))
		return arr
	return value
