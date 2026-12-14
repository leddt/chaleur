extends RefCounted
## Pure helpers of the lobby's driver table (no widgets, no Net calls):
## the table rows of a lobby view as this device sees them (driver_table.gd
## keys), and the host's seat edits (for Net.set_seats) built from the view.
## Every edit returns an empty array when it does not apply.

const MAX_SEATS := 6


## Table rows of [param view] seen by seat [param me] ([param host]: the
## host edits every seat it owns; a client only its own name and colour).
static func rows(view: Dictionary, me: int, host: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seats: Array = view.get("seats", [])
	for i in seats.size():
		var s: Dictionary = seats[i]
		var kind := str(s.get("kind", "bot"))
		var open := bool(s.get("open", false))
		var mine := i == me
		# Type seen from this device: humans here are « Humain », others « À distance ».
		var shown := "remote"
		if open or kind == "bot":
			shown = "open" if open else "bot"
		elif mine or (kind == "human" and host):
			shown = "human"
		var owned := host and kind != "remote"
		# Seat 0 is always the host's own (without / with_kind_toggled keep it).
		var host_seat := i == 0 and kind == "human" and not host
		var d := {"name": str(s.get("name", "")), "color_index": int(s.get("color_index", 0)), "kind": shown,
				"bot_level": int(s.get("bot_level", SeatInfo.BALANCED)), "handicap": int(s.get("handicap", 0)),
				"me": mine, "tag": Txt.Net.YOU if mine else (Txt.Net.HOST_MARK if host_seat else ""),
				"state": _state(s, kind, open), "edit_name": owned or mine, "edit_color": owned or mine,
				"edit_kind": owned and not mine and i > 0, "edit_level": owned and kind == "bot",
				"edit_handicap": host, "action": "", "action_block": ""}
		if mine:
			d["name_tip"] = Txt.Net.NAME_TIP
		if host and not mine and i > 0:
			d["action"] = "kick" if kind == "remote" and not open else "remove"
		out.append(d)
	return out


static func _state(s: Dictionary, kind: String, open: bool) -> String:
	if open:
		return "waiting"
	if kind != "remote":
		return "ready"
	if not bool(s.get("connected", true)):
		return "offline"
	return "ready" if bool(s.get("ready", false)) else "not_ready"


## SeatInfo list of a lobby view (for Net.set_seats).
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


## Seats with one more [param kind] ("human" | "bot" | "remote"): free colour
## and name (an online place gets its player's).
static func with_seat(view: Dictionary, kind: String) -> Array[SeatInfo]:
	var seats := seats_of(view)
	if seats.size() >= MAX_SEATS:
		return [] as Array[SeatInfo]
	match kind:
		"human":
			seats.append(SeatInfo.human(free_name(view), free_color(view)))
		"remote":
			seats.append(SeatInfo.make("", free_color(view), SeatInfo.Kind.REMOTE))
		_:
			seats.append(SeatInfo.bot(free_name(view), free_color(view), SeatInfo.BALANCED))
	return seats


## Seats without seat [param i] (the host's own seat 0 stays).
static func without(view: Dictionary, i: int) -> Array[SeatInfo]:
	var seats := seats_of(view)
	if i <= 0 or i >= seats.size():
		return [] as Array[SeatInfo]
	seats.remove_at(i)
	return seats


## Computer [param i] at [param level] (Prudent / Équilibré / Agressif).
static func with_level(view: Dictionary, i: int, level: int) -> Array[SeatInfo]:
	var seats := seats_of(view)
	if i < 0 or i >= seats.size() or not seats[i].is_bot():
		return [] as Array[SeatInfo]
	seats[i].bot_level = clampi(level, SeatInfo.PRUDENT, SeatInfo.AGGRESSIVE)
	return seats


## Seat [param i] of this device switched between human and computer.
static func with_kind_toggled(view: Dictionary, i: int) -> Array[SeatInfo]:
	var seats := seats_of(view)
	if i <= 0 or i >= seats.size() or seats[i].is_remote():
		return [] as Array[SeatInfo]
	seats[i].kind = SeatInfo.Kind.HUMAN if seats[i].is_bot() else SeatInfo.Kind.BOT
	return seats


## Seat [param i] renamed (trimmed, not empty, not a held online seat).
static func with_name(view: Dictionary, i: int, new_name: String) -> Array[SeatInfo]:
	var seats := seats_of(view)
	var clean := new_name.strip_edges().left(14)
	if i < 0 or i >= seats.size() or seats[i].is_remote() or clean == "" or clean == seats[i].name:
		return [] as Array[SeatInfo]
	seats[i].name = clean
	return seats


## Seat [param i] with the next free colour.
static func with_next_color(view: Dictionary, i: int) -> Array[SeatInfo]:
	var seats := seats_of(view)
	if i < 0 or i >= seats.size() or seats[i].is_remote():
		return [] as Array[SeatInfo]
	seats[i].color_index = next_color(view, i)
	return seats


## Handicaps with seat [param i] at [param handicap].
static func with_handicap(view: Dictionary, i: int, handicap: int) -> Array[int]:
	var out := handicaps_of(view)
	if i < 0 or i >= out.size():
		return [] as Array[int]
	out[i] = clampi(handicap, 0, RaceConfig.MAX_HANDICAP)
	return out


## Colour after seat [param i]'s that no other car uses (wraps; its own if
## none). [param from] >= 0: start after that colour instead (a client's
## colour sent to the host but not yet in the view).
static func next_color(view: Dictionary, i: int, from: int = -1) -> int:
	var seats: Array = view.get("seats", [])
	var current := int((seats[i] as Dictionary).get("color_index", 0)) if i >= 0 and i < seats.size() else 0
	if from >= 0:
		current = from
	var used := _used_colors(view, i)
	var n := Palette.player_color_count()
	for step in range(1, n + 1):
		if not (current + step) % n in used:
			return (current + step) % n
	return current


static func free_color(view: Dictionary) -> int:
	var used := _used_colors(view, -1)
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


## Colours of the cars except seat [param except] (open places have none).
static func _used_colors(view: Dictionary, except: int) -> Array[int]:
	var used: Array[int] = []
	var seats: Array = view.get("seats", [])
	for j in seats.size():
		if j != except and not bool((seats[j] as Dictionary).get("open", false)):
			used.append(int((seats[j] as Dictionary).get("color_index", 0)))
	return used
