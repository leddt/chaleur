extends RefCounted
## Pure helpers of the online lobby screen (no widgets, no Net calls):
## what the player typed to join, seat edits of the host built from the
## public lobby view (Net.lobby()), why "Lancer" is disabled, Garage modes.

const MAX_SEATS := 6
const GARAGE_MODES: Array[String] = ["off", "draft", "quick"]
const DEFAULT_PORT := 7777
const DEFAULT_NORAY_PORT := 8890


## What a join text means: {"kind": "noray", "code", "port"} for a share code
## `server[:port]:oid`, {"kind": "direct", "address", "port"} for `ip[:port]`,
## {} when empty or unusable.
static func join_target(text: String) -> Dictionary:
	var t := text.strip_edges()
	if t == "" or t.contains(" "):
		return {}
	var parts := t.split(":")
	var last := parts[parts.size() - 1]
	if parts.size() == 1:
		return {"kind": "direct", "address": t, "port": DEFAULT_PORT}
	if last.is_valid_int():
		if parts.size() != 2 or parts[0] == "":
			return {}
		return {"kind": "direct", "address": parts[0], "port": int(last)}
	if last == "" or parts[0] == "":
		return {}
	if parts.size() == 3 and parts[1].is_valid_int():
		return {"kind": "noray", "code": "%s:%s" % [parts[0], last], "port": int(parts[1])}
	if parts.size() != 2:
		return {}
	return {"kind": "noray", "code": t, "port": DEFAULT_NORAY_PORT}


## Noray server setting "host" or "host:port" → {"host", "port"}.
static func noray_server(text: String) -> Dictionary:
	var t := text.strip_edges()
	var idx := t.rfind(":")
	if idx > 0 and t.substr(idx + 1).is_valid_int():
		return {"host": t.substr(0, idx), "port": int(t.substr(idx + 1))}
	return {"host": t, "port": DEFAULT_NORAY_PORT}


## SeatInfo list of a lobby view (for Net.set_seats), with handicaps.
static func seats_of(view: Dictionary) -> Array[SeatInfo]:
	var out: Array[SeatInfo] = []
	for s: Dictionary in view.get("seats", []):
		out.append(SeatInfo.make(str(s.get("name", "")), int(s.get("color_index", 0)),
				SeatInfo.kind_from_key(str(s.get("kind", "bot"))), int(s.get("bot_level", SeatInfo.BALANCED))))
	return out


static func handicaps_of(view: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for s: Dictionary in view.get("seats", []):
		out.append(int(s.get("handicap", 0)))
	return out


## Seats with one more computer (free colour and name). Empty if full.
static func with_bot(view: Dictionary) -> Array[SeatInfo]:
	var seats := seats_of(view)
	if seats.size() >= MAX_SEATS:
		return [] as Array[SeatInfo]
	seats.append(SeatInfo.bot(free_name(view), free_color(view), SeatInfo.BALANCED))
	return seats


## Seats with one more open online place. Empty if full.
static func with_remote(view: Dictionary) -> Array[SeatInfo]:
	var seats := seats_of(view)
	if seats.size() >= MAX_SEATS:
		return [] as Array[SeatInfo]
	seats.append(SeatInfo.make("", free_color(view), SeatInfo.Kind.REMOTE))
	return seats


## Seats without seat [param i] (the host's own seat 0 stays).
static func without(view: Dictionary, i: int) -> Array[SeatInfo]:
	var seats := seats_of(view)
	if i <= 0 or i >= seats.size():
		return [] as Array[SeatInfo]
	seats.remove_at(i)
	return seats


## Seats with computer [param i] at its next level (Prudent → Équilibré → Agressif).
static func with_next_level(view: Dictionary, i: int) -> Array[SeatInfo]:
	var seats := seats_of(view)
	if i < 0 or i >= seats.size() or not seats[i].is_bot():
		return [] as Array[SeatInfo]
	seats[i].bot_level = (seats[i].bot_level + 1) % 3
	return seats


static func free_color(view: Dictionary) -> int:
	var used: Array[int] = []
	for s: Dictionary in view.get("seats", []):
		if not bool(s.get("open", false)):
			used.append(int(s.get("color_index", 0)))
	for c in Palette.player_color_count():
		if not c in used:
			return c
	return 0


static func free_name(view: Dictionary) -> String:
	var used: Array[String] = []
	for s: Dictionary in view.get("seats", []):
		used.append(str(s.get("name", "")).to_lower())
	for i in 12:
		var cand := Txt.UI.default_name(i)
		if not cand.to_lower() in used:
			return cand
	return Txt.UI.seat_fallback_name(view.get("seats", []).size() + 1)


## French reason why the host cannot start yet ("" when every remote seat
## is held, connected and ready).
static func start_blocker(view: Dictionary) -> String:
	var seats: Array = view.get("seats", [])
	if seats.is_empty():
		return Txt.Net.error("player_count")
	for s: Dictionary in seats:
		if str(s.get("kind", "")) != "remote":
			continue
		if bool(s.get("open", false)):
			return Txt.Net.start_blocker("open", "")
		if not bool(s.get("connected", true)):
			return Txt.Net.start_blocker("offline", str(s.get("name", "")))
		if not bool(s.get("ready", false)):
			return Txt.Net.start_blocker("not_ready", str(s.get("name", "")))
	return ""


## Garage dictionary (RaceConfig.garage) of a mode ("off" | "draft" | "quick").
static func garage_of(mode: String) -> Dictionary:
	return {"enabled": mode != "off", "regular": true, "advanced": false, "quick_start": mode == "quick"}


static func garage_mode(garage: Dictionary) -> String:
	if not bool(garage.get("enabled", false)):
		return "off"
	return "quick" if bool(garage.get("quick_start", false)) else "draft"


static func garage_name(mode: String) -> String:
	return {"off": Txt.UI.GARAGE_OFF, "draft": Txt.UI.GARAGE_DRAFT, "quick": Txt.UI.GARAGE_QUICK}.get(mode, Txt.UI.GARAGE_OFF)


## This device's seat in a lobby view: the client's seat, or the host's
## first local human.
static func my_seat(view: Dictionary, host: bool, client_seat: int) -> int:
	if not host:
		return client_seat
	var seats: Array = view.get("seats", [])
	for i in seats.size():
		if str((seats[i] as Dictionary).get("kind", "")) == "human":
			return i
	return -1


## Laps shown for a lobby view (0 = the track's default: the local file for
## a built-in track, the received document for a player track).
static func laps_of(view: Dictionary) -> int:
	var laps := int(view.get("laps", 0))
	if laps > 0:
		return laps
	var track_id := str(view.get("track_id", ""))
	var doc: Variant = view.get("track_doc")
	if TrackLibrary.is_user_id(track_id) and doc is Dictionary:
		return clampi(int((doc as Dictionary).get("default_laps", 1)), 1, 3)
	var info := TrackLibrary.info(track_id) if TrackLibrary.is_builtin_id(track_id) else null
	return info.default_laps if info != null else 1


## What the lobby shows of its track, from the view only (a client may not
## have the host's player track): {id, name, builtin, stats}. [param track]
## (Net.lobby_track(), may be null) gives the stats line.
static func track_display(view: Dictionary, track: TrackModel, laps: int) -> Dictionary:
	var track_id := str(view.get("track_id", ""))
	var shown_name := str(view.get("track_name", ""))
	if shown_name == "":
		shown_name = track.name if track != null else track_id
	var stats := ""
	if track != null:
		stats = Txt.Tracks.stats_line(track.space_count(), track.corners().size(), laps)
	return {"id": track_id, "name": shown_name, "stats": stats,
			"builtin": bool(view.get("track_builtin", not TrackLibrary.is_user_id(track_id)))}


## Seat label: "Humain local", "Humain à distance", "Ordinateur · Équilibré"
## ([param on_host]: seen on the host's device, where "human" seats are local).
static func kind_label(seat: Dictionary, on_host: bool = true) -> String:
	match str(seat.get("kind", "")):
		"human":
			return Txt.Net.KIND_LOCAL if on_host else Txt.Net.KIND_REMOTE
		"remote":
			return Txt.Net.OPEN_SEAT if bool(seat.get("open", false)) else Txt.Net.KIND_REMOTE
	return Txt.UI.bot_label(int(seat.get("bot_level", SeatInfo.BALANCED)))


## Remote players connected to the host's lobby.
static func connected_players(view: Dictionary) -> int:
	var n := 0
	for s: Dictionary in view.get("seats", []):
		if str(s.get("kind", "")) == "remote" and not bool(s.get("open", false)) and bool(s.get("connected", false)):
			n += 1
	return n


## {"name", "color"} prefilled on the lobby: the identity used online this run,
## else the one saved from a previous launch, else the first human of the last
## local setup, else the first default name.
static func default_identity(net_name: String, net_color: int, last_seats: Array, saved: Dictionary = {}) -> Dictionary:
	if net_name != "":
		return {"name": net_name, "color": net_color}
	if str(saved.get("name", "")).strip_edges() != "":
		return {"name": str(saved["name"]).strip_edges(), "color": int(saved.get("color", 0))}
	for s: Dictionary in last_seats:
		if str(s.get("kind", "")) == "human" and str(s.get("name", "")).strip_edges() != "":
			return {"name": str(s["name"]).strip_edges(), "color": int(s.get("color_index", 0))}
	return {"name": Txt.UI.default_name(0), "color": 0}
