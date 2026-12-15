extends RefCounted
## Lobby protocol of online play: version handshake, registration, ready
## flags, lobby broadcast. Match messages (cmd, batch, start…) are in
## session/match_wire.gd. Wire format and checks: net/README.md.
##
## Every message is a Dictionary with a String `"t"` key, encoded with
## `var_to_bytes` (never objects) and decoded with `bytes_to_var` (objects
## refused). Every received message is validated here before use.

const MatchWire := preload("res://session/match_wire.gd")

## Bump on any wire change: a client of another version is refused cleanly.
## 3: client `identity` (name / colour from the lobby), typed seat levels.
const PROTOCOL_VERSION := 3
const GAME := "chaleur"

const HELLO := "hello"          # client → host
const READY := "ready"          # client → host
const IDENTITY := "identity"    # client → host: own name / colour in the lobby
const WELCOME := "welcome"      # host → client
const REFUSE := "refuse"        # host → client, then the host drops the peer
const LOBBY := "lobby"          # host → clients
const TO_LOBBY := "to_lobby"    # host → clients: the match is closed

const NAME_MAX := 20
const TOKEN_MIN := 16
const TOKEN_MAX := 64
const COLOR_COUNT := 6
## Messages bigger than this are zstd-compressed.
const COMPRESS_OVER := 1024
## Largest packet a client may send (a command is ~200 bytes).
const MAX_CLIENT_PACKET := 16 * 1024
## Largest packet the host may send (a START with snapshot is ~20 kB).
const MAX_HOST_PACKET := 4 * 1024 * 1024

## Refusal reason keys (Txt.Net.error): version_mismatch, bad_hello,
## bad_name, lobby_full, match_running, not_registered.


## Packet = 1 flag byte + payload: 0 = raw var_to_bytes, 1 = u32 size +
## zstd(var_to_bytes) (used above COMPRESS_OVER bytes; a batch shrinks ~6x).
static func encode(msg: Dictionary) -> PackedByteArray:
	var raw := var_to_bytes(msg)
	var out := PackedByteArray()
	if raw.size() <= COMPRESS_OVER:
		out.append(0)
		out.append_array(raw)
		return out
	out.resize(5)
	out[0] = 1
	out.encode_u32(1, raw.size())
	out.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
	return out


## {} when [param bytes] is not a Dictionary with a String "t", or when the
## packet or its declared decompressed size exceeds [param max_size].
static func decode(bytes: PackedByteArray, max_size: int) -> Dictionary:
	if bytes.size() < 9 or bytes.size() > max_size:
		return {}
	var raw: PackedByteArray
	if bytes[0] == 0:
		raw = bytes.slice(1)
	elif bytes[0] == 1:
		var size := bytes.decode_u32(1)
		if size < 8 or size > max_size:
			return {}
		raw = bytes.slice(5).decompress(size, FileAccess.COMPRESSION_ZSTD)
		if raw.size() != size:
			return {}
	else:
		return {}
	if raw.size() < 8 or (raw.decode_u32(0) & 0xFFFF) != TYPE_DICTIONARY:
		return {}
	var v: Variant = bytes_to_var(raw)
	if not v is Dictionary or not (v as Dictionary).get("t") is String:
		return {}
	return v


static func hello(player_name: String, color: int, token: String) -> Dictionary:
	return {"t": HELLO, "game": GAME, "v": PROTOCOL_VERSION, "name": player_name, "color": color, "token": token}


## "" if [param msg] is an acceptable hello, else a refusal reason key.
static func check_hello(msg: Dictionary) -> String:
	if not (msg.get("t") is String and msg["t"] == HELLO and msg.get("game") is String and msg["game"] == GAME):
		return "bad_hello"
	if not msg.get("v") is int or int(msg["v"]) != PROTOCOL_VERSION:
		return "version_mismatch"
	if not (msg.get("color") is int and msg.get("token") is String and msg.get("name") is String):
		return "bad_hello"
	var token: String = msg["token"]
	if token.length() < TOKEN_MIN or token.length() > TOKEN_MAX or not is_token(token):
		return "bad_hello"
	if clean_name(msg["name"]) == "":
		return "bad_name"
	return ""


## Trimmed name without control characters, at most NAME_MAX characters.
static func clean_name(raw: String) -> String:
	var out := ""
	for ch in raw.strip_edges():
		if ch.unicode_at(0) >= 32 and ch.unicode_at(0) != 127:
			out += ch
	return out.strip_edges().left(NAME_MAX)


## Preferred colour index clamped to the palette.
static func clean_color(raw: int) -> int:
	return clampi(raw, 0, COLOR_COUNT - 1)


## "" if a client → host message is well formed, else "bad_message".
## (hello has its own check_hello.)
static func check_from_client(msg: Dictionary) -> String:
	match str(msg.get("t", "")):
		READY:
			return "" if msg.get("on") is bool and msg.size() == 2 else "bad_message"
		IDENTITY:
			return "" if msg.get("name") is String and msg.get("color") is int and msg.size() == 3 else "bad_message"
		MatchWire.CMD:
			return "" if msg.size() == 4 else "bad_message"
		MatchWire.RESYNC:
			return "" if msg.size() == 1 else "bad_message"
	return "bad_message"


## "" if a host → client lobby message is well formed, else "bad_message".
static func check_from_host(msg: Dictionary) -> String:
	match str(msg.get("t", "")):
		WELCOME:
			return "" if msg.get("seat") is int and msg.get("v") is int else "bad_message"
		REFUSE:
			return "" if msg.get("reason") is String else "bad_message"
		LOBBY:
			# `refused`: only in the copy sent to a peer whose identity was refused.
			var refused_ok: bool = not msg.has("refused") or msg["refused"] is String
			return "" if refused_ok and check_lobby_view(msg.get("lobby")) else "bad_message"
		TO_LOBBY:
			return ""
	if str(msg.get("t", "")) in MatchWire.TYPES:
		return MatchWire.check_from_host(msg)
	return "bad_message"


## Shape of the public lobby view (lobby_model.gd public_view()).
static func check_lobby_view(v: Variant) -> bool:
	if not v is Dictionary:
		return false
	var d: Dictionary = v
	if not (d.get("track_id") is String and d.get("laps") is int and d.get("garage") is Dictionary
			and d.get("in_race") is bool and d.get("seats") is Array
			and d.get("track_name") is String and d.get("track_builtin") is bool
			and (not d.has("track_doc") or d["track_doc"] is Dictionary)):
		return false
	var seats: Array = d["seats"]
	if seats.size() > MatchWire.MAX_SEATS:
		return false
	for s: Variant in seats:
		if not s is Dictionary:
			return false
		var sd: Dictionary = s
		if not (sd.get("kind") is String and sd.get("name") is String and sd.get("color_index") is int
				and sd.get("ready") is bool and sd.get("open") is bool
				and sd.get("bot_level") is int and sd.get("handicap") is int):
			return false
	return true


## Garage options of the lobby (RaceConfig.garage) with only the known
## boolean keys (the host stores this, never what it was given).
static func clean_garage(raw: Dictionary) -> Dictionary:
	var out := {}
	for key: String in ["enabled", "regular", "advanced", "quick_start"]:
		out[key] = raw.get(key) is bool and bool(raw[key])
	if not raw.has("regular"):
		out["regular"] = true
	return out


## Lowercase hex only (no sign, no "0x": String.is_valid_hex_number accepts both).
static func is_token(text: String) -> bool:
	for ch in text:
		if not ch in "0123456789abcdef":
			return false
	return text != ""


## A fresh random reconnect token (hex).
static func new_token() -> String:
	var bytes := Crypto.new().generate_random_bytes(16)
	return bytes.hex_encode()
