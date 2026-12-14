extends RefCounted
## State of the "Course locale" setup screen, independent of the widgets:
## seats, track, laps, Garage options, seed. Builds the SeatInfo list and
## RaceConfig given to Session.start_local, validates with French messages,
## and converts to / from Settings.last_seats.

const MAX_SEATS := RaceConfig.MAX_PLAYERS
const MIN_LAPS := 1
const MAX_LAPS := 3
const GARAGE_MODES: Array[String] = ["off", "draft", "quick"]
const NAME_MAX := 14

var track_id := ""
var laps := 2
## "off" | "draft" | "quick".
var garage_mode := "off"
var pool_regular := true
var pool_advanced := false
## Empty = random seed.
var seed_text := ""
## [{name, color_index, kind: "human"|"bot", bot_level, handicap}], index = seat.
var seats: Array[Dictionary] = []


## Prefills the seats from Settings.last_seats (or Léa + 3 computers).
func load_seats(last: Array) -> void:
	seats.clear()
	for d: Variant in last:
		if not d is Dictionary or seats.size() >= MAX_SEATS:
			continue
		var e := d as Dictionary
		var color := int(e.get("color_index", seats.size()))
		if color < 0 or color >= Palette.player_color_count() or _color_used(color):
			color = free_color()
		seats.append(_seat(str(e.get("name", "")).strip_edges(), color,
				"bot" if str(e.get("kind", "human")) == "bot" else "human", int(e.get("bot_level", SeatInfo.BALANCED))))
		seats[-1]["handicap"] = clampi(int(e.get("handicap", 0)), 0, RaceConfig.MAX_HANDICAP)
	if seats.is_empty():
		seats.append(_seat(Txt.UI.default_name(0), 0, "human", SeatInfo.BALANCED))
		for i in range(1, 4):
			seats.append(_seat(Txt.UI.default_name(i), i, "bot", [SeatInfo.BALANCED, SeatInfo.AGGRESSIVE, SeatInfo.PRUDENT][i % 3]))


func set_track(id: String, default_laps: int) -> void:
	track_id = id
	laps = clampi(default_laps, MIN_LAPS, MAX_LAPS)


## Adds a seat of [param kind] ("human" | "bot"; "" = a computer, or a human
## if there is none) with a free colour and an unused default name. False
## when full.
func add_seat(kind: String = "") -> bool:
	if seats.size() >= MAX_SEATS:
		return false
	if kind != "human" and kind != "bot":
		kind = "bot" if human_count() > 0 else "human"
	seats.append(_seat(free_name(), free_color(), kind, SeatInfo.BALANCED))
	return true


func remove_seat(i: int) -> bool:
	if seats.size() <= 1 or i < 0 or i >= seats.size():
		return false
	seats.remove_at(i)
	return true


func set_seat(i: int, key: String, value: Variant) -> void:
	if i < 0 or i >= seats.size():
		return
	if key == "name":
		value = str(value).substr(0, NAME_MAX)
	seats[i][key] = value


## Driver table rows (driver_table.gd keys): every cell editable here.
func rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in seats:
		var d := s.duplicate()
		d.merge({"edit_name": true, "edit_color": true, "edit_kind": true, "edit_level": true,
				"edit_handicap": true, "action": "remove",
				"action_block": "" if seats.size() > 1 else Txt.UI.SETUP_LAST_SEAT})
		out.append(d)
	return out


## Next colour not used by another seat (wraps around).
func cycle_color(i: int) -> int:
	var n := Palette.player_color_count()
	var c := int(seats[i]["color_index"])
	for step in range(1, n + 1):
		var cand := (c + step) % n
		if not _color_used(cand, i):
			seats[i]["color_index"] = cand
			return cand
	return c


func free_color() -> int:
	for c in Palette.player_color_count():
		if not _color_used(c):
			return c
	return 0


func free_name() -> String:
	var used := seats.map(func(s: Dictionary) -> String: return str(s["name"]).to_lower())
	for i in 12:
		var cand := Txt.UI.default_name(i)
		if not cand.to_lower() in used:
			return cand
	return Txt.UI.seat_fallback_name(seats.size() + 1)


func human_count() -> int:
	return seats.filter(func(s: Dictionary) -> bool: return s["kind"] == "human").size()


## French message of the first problem, "" when the race can start.
func validate() -> String:
	if track_id == "":
		return Txt.reason(&"track")
	if seats.is_empty() or seats.size() > MAX_SEATS:
		return Txt.reason(&"player_count")
	var names: Array[String] = []
	for i in seats.size():
		var n := str(seats[i]["name"]).strip_edges()
		if n == "":
			return Txt.UI.setup_error_name_empty(i + 1)
		if n.to_lower() in names:
			return Txt.UI.setup_error_name_twice(n)
		names.append(n.to_lower())
	if garage_mode == "draft" and not pool_regular and not pool_advanced:
		return Txt.reason(&"garage_pool")
	if seed_text.strip_edges() != "" and not _seed_valid():
		return Txt.UI.SETUP_ERROR_SEED
	return ""


func build_seats() -> Array[SeatInfo]:
	var out: Array[SeatInfo] = []
	for s in seats:
		var kind := SeatInfo.Kind.BOT if s["kind"] == "bot" else SeatInfo.Kind.HUMAN
		out.append(SeatInfo.make(str(s["name"]).strip_edges(), int(s["color_index"]), kind, int(s["bot_level"])))
	return out


## Config for Session.start_local ([param random_seed] used when no seed typed).
func build_config(random_seed: int = -1) -> RaceConfig:
	var c := RaceConfig.new()
	for s in seats:
		c.players.append({"name": str(s["name"]).strip_edges(), "handicap": clampi(int(s["handicap"]), 0, RaceConfig.MAX_HANDICAP)})
	c.laps = laps
	if _seed_valid():
		c.seed = int(seed_text.strip_edges())
	else:
		c.seed = random_seed if random_seed >= 0 else randi() % 1000000
	c.garage = {
		"enabled": garage_mode != "off",
		"regular": pool_regular or garage_mode == "quick",
		"advanced": pool_advanced and garage_mode == "draft",
		"quick_start": garage_mode == "quick",
	}
	return c


## Settings.last_seats entries (handicaps included).
func to_last_seats() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in seats:
		out.append({"name": str(s["name"]).strip_edges(), "color_index": int(s["color_index"]),
				"kind": str(s["kind"]), "bot_level": int(s["bot_level"]), "handicap": int(s["handicap"])})
	return out


func _seed_valid() -> bool:
	var t := seed_text.strip_edges()
	return t.is_valid_int() and int(t) >= 0


func _color_used(c: int, except: int = -1) -> bool:
	for i in seats.size():
		if i != except and int(seats[i]["color_index"]) == c:
			return true
	return false


static func _seat(seat_name: String, color: int, kind: String, level: int) -> Dictionary:
	return {"name": seat_name, "color_index": color, "kind": kind,
			"bot_level": clampi(level, SeatInfo.PRUDENT, SeatInfo.AGGRESSIVE), "handicap": 0}
