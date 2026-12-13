class_name SeatInfo
extends RefCounted
## One seat of a match (DESIGN §5.1). The seat index in `Session.seats` is the
## engine player id. Handicaps live in RaceConfig.players (core README). Serializable with `to_dict` / `from_dict` (JSON-safe).

enum Kind { HUMAN, BOT, REMOTE }

## Bot levels, same values as BotDriver.PRUDENT / BALANCED / AGGRESSIVE.
const PRUDENT := BotDriver.PRUDENT
const BALANCED := BotDriver.BALANCED
const AGGRESSIVE := BotDriver.AGGRESSIVE

const _KIND_KEYS: Array[String] = ["human", "bot", "remote"]

var name: String = ""
## Seat colour (Palette.player_color(color_index)).
var color_index: int = 0
var kind: Kind = Kind.HUMAN
## BotDriver level, used when kind == BOT.
var bot_level: int = BALANCED


static func make(p_name: String, p_color_index: int, p_kind: Kind = Kind.HUMAN, p_bot_level: int = BALANCED) -> SeatInfo:
	var s := SeatInfo.new()
	s.name = p_name
	s.color_index = p_color_index
	s.kind = p_kind
	s.bot_level = clampi(p_bot_level, PRUDENT, AGGRESSIVE)
	return s


static func human(p_name: String, p_color_index: int) -> SeatInfo:
	return make(p_name, p_color_index, Kind.HUMAN)


static func bot(p_name: String, p_color_index: int, level: int = BALANCED) -> SeatInfo:
	return make(p_name, p_color_index, Kind.BOT, level)


func is_human() -> bool:
	return kind == Kind.HUMAN


func is_bot() -> bool:
	return kind == Kind.BOT


func is_remote() -> bool:
	return kind == Kind.REMOTE


## "human" / "bot" / "remote" (same keys as Settings.last_seats).
func kind_key() -> String:
	return _KIND_KEYS[kind]


static func kind_from_key(key: String) -> Kind:
	var i := _KIND_KEYS.find(key)
	return (i as Kind) if i >= 0 else Kind.HUMAN


func duplicate_seat() -> SeatInfo:
	return SeatInfo.from_dict(to_dict())


func to_dict() -> Dictionary:
	return {
		"name": name, "color_index": color_index, "kind": kind_key(),
		"bot_level": bot_level,
	}


static func from_dict(d: Dictionary) -> SeatInfo:
	return make(str(d.get("name", "")), int(d.get("color_index", 0)),
			kind_from_key(str(d.get("kind", "human"))), int(d.get("bot_level", BALANCED)))


static func list_to_dicts(seats: Array[SeatInfo]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in seats:
		out.append(s.to_dict())
	return out


static func list_from_dicts(items: Array) -> Array[SeatInfo]:
	var out: Array[SeatInfo] = []
	for d: Variant in items:
		if d is Dictionary:
			out.append(SeatInfo.from_dict(d))
	return out
