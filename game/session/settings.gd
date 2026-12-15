extends Node
## Persistent user preferences (autoload `Settings`), stored in `user://settings.cfg`.
##
## Every setter clamps/sanitizes, applies its side effect (bus volume, window
## mode), emits [signal changed] with its key and queues a save.
## Keys: `volume_master`, `volume_music`, `volume_sfx`, `volume_ui`,
## `volume_ambience`, `anim_speed`, `fullscreen`, `show_hints`, `last_seats`,
## `noray_server`, `online_identity`.

## Emitted after a value actually changed (not on load).
signal changed(key: StringName)

const DEFAULT_PATH := "user://settings.cfg"
## Animation speed presets: "Normal", "Rapide", "Instantané".
const ANIM_NORMAL := 1.0
const ANIM_FAST := 1.6
const ANIM_INSTANT := 0.0
## Audio buses (see `res://audio/bus_layout.tres`) that have a user volume.
const VOLUME_BUSES: Array[StringName] = [&"Master", &"Music", &"Sfx", &"Ui", &"Ambience"]
const DEFAULT_VOLUMES := {&"Master": 1.0, &"Music": 0.8, &"Sfx": 1.0, &"Ui": 1.0, &"Ambience": 0.8}
const MAX_SEATS := 6
const SEAT_KINDS: Array[String] = ["human", "bot"]

## Animation speed multiplier: 1.0 normal, 1.6 fast, 0.0 = instant (skip tweens).
var anim_speed: float:
	get:
		return _anim_speed
	set(value):
		value = maxf(value, 0.0)
		if is_equal_approx(value, _anim_speed):
			return
		_anim_speed = value
		_commit(&"anim_speed")

var fullscreen: bool:
	get:
		return _fullscreen
	set(value):
		if value == _fullscreen:
			return
		_fullscreen = value
		_apply_fullscreen()
		_commit(&"fullscreen")

## Contextual first-time hints in the race UI.
var show_hints: bool:
	get:
		return _show_hints and not hints_muted
	set(value):
		if value == _show_hints:
			return
		_show_hints = value
		_commit(&"show_hints")

## QA runs (`--scenario` shots): hide the hints for this run only, never saved.
var hints_muted := false

## Noray relay server, "host" or "host:port". Empty by default, as in v1 (the
## player types it, or it is learned from a pasted share code).
var noray_server: String:
	get:
		return _noray_server
	set(value):
		value = value.strip_edges()
		if value == _noray_server:
			return
		_noray_server = value
		_commit(&"noray_server")

## Seats of the last local race setup, to prefill the setup screen (max 6).
## Entry: `{"name": String, "color_index": int, "kind": "human"|"bot", "bot_level": int}`.
## The getter returns a copy: assign a whole array to change it.
var last_seats: Array[Dictionary]:
	get:
		return _last_seats.duplicate(true)
	set(value):
		var clean := _sanitize_seats(value)
		if clean == _last_seats:
			return
		_last_seats = clean
		_commit(&"last_seats")

## Last online `{"name": String, "color": int}` (lobby prefill), `{}` before any.
var online_identity: Dictionary:
	get:
		return _online_identity.duplicate()
	set(value):
		var clean := _sanitize_identity(value)
		if clean != _online_identity:
			_online_identity = clean
			_commit(&"online_identity")
var _online_identity: Dictionary = {}
var _path := DEFAULT_PATH
var _volumes: Dictionary[StringName, float] = {}
var _anim_speed := ANIM_NORMAL
var _fullscreen := false
var _show_hints := true
var _noray_server := ""
var _last_seats: Array[Dictionary] = []
var _bus_base_db: Dictionary[StringName, float] = {}
var _save_queued := false


func _ready() -> void:
	load_settings()


## Loads from `path` (defaults for anything missing or malformed) and applies
## the audio/display side effects. Does not emit [signal changed]. Later saves
## go to the same path.
func load_settings(path: String = DEFAULT_PATH) -> void:
	_path = path
	var cfg := ConfigFile.new()
	cfg.load(path)  # A missing file leaves every key at its default.
	for bus in VOLUME_BUSES:
		_volumes[bus] = clampf(_read_float(cfg, "audio", _volume_key(bus), DEFAULT_VOLUMES[bus]), 0.0, 1.0)
		_apply_volume(bus)
	_anim_speed = maxf(_read_float(cfg, "display", "anim_speed", ANIM_NORMAL), 0.0)
	_fullscreen = _read_bool(cfg, "display", "fullscreen", false)
	_show_hints = _read_bool(cfg, "game", "show_hints", true)
	var server: Variant = cfg.get_value("net", "noray_server", "")
	_noray_server = (server as String).strip_edges() if server is String else ""
	var seats: Variant = cfg.get_value("players", "last_seats", [])
	_last_seats = _sanitize_seats(seats as Array if seats is Array else [])
	_online_identity = _sanitize_identity(cfg.get_value("net", "online_identity", {}))
	_apply_fullscreen()


## Writes every setting to disk now. Setters already queue a deferred save;
## call this to flush immediately.
func save() -> Error:
	_save_queued = false
	var cfg := ConfigFile.new()
	for bus in VOLUME_BUSES:
		cfg.set_value("audio", _volume_key(bus), _volumes[bus])
	cfg.set_value("display", "anim_speed", _anim_speed)
	cfg.set_value("display", "fullscreen", _fullscreen)
	cfg.set_value("game", "show_hints", _show_hints)
	cfg.set_value("net", "noray_server", _noray_server)
	cfg.set_value("net", "online_identity", _online_identity)
	cfg.set_value("players", "last_seats", _last_seats)
	return cfg.save(_path)


## User volume of `bus` (one of [constant VOLUME_BUSES]), linear 0..1.
func get_volume(bus: StringName) -> float:
	return _volumes.get(bus, 1.0)


## Sets the user volume of `bus` (linear 0..1; 0 mutes the bus).
func set_volume(bus: StringName, value: float) -> void:
	if bus not in VOLUME_BUSES:
		push_error("Settings: unknown volume bus %s" % bus)
		return
	value = clampf(value, 0.0, 1.0)
	if is_equal_approx(value, _volumes[bus]):
		return
	_volumes[bus] = value
	_apply_volume(bus)
	_commit(StringName(_volume_key(bus)))


## True when animations should be skipped entirely.
func is_instant() -> bool:
	return is_zero_approx(_anim_speed)


## A nominal animation duration scaled by [member anim_speed] (0 when instant).
func scaled_duration(seconds: float) -> float:
	return 0.0 if is_instant() else seconds / _anim_speed


## F11 / Alt+Entrée toggle fullscreen on every screen.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_F11 or (key.alt_pressed and key.keycode in [KEY_ENTER, KEY_KP_ENTER]):
		fullscreen = not fullscreen
		get_viewport().set_input_as_handled()


func _commit(key: StringName) -> void:
	changed.emit(key)
	if not _save_queued:
		_save_queued = true
		save.call_deferred()


func _apply_volume(bus: StringName) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		return
	if not _bus_base_db.has(bus):
		_bus_base_db[bus] = AudioServer.get_bus_volume_db(index)  # mix trim from bus_layout.tres
	var value: float = _volumes[bus]
	AudioServer.set_bus_mute(index, is_zero_approx(value))
	AudioServer.set_bus_volume_db(index, _bus_base_db[bus] + linear_to_db(maxf(value, 0.0001)))


func _apply_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if _fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)


static func _volume_key(bus: StringName) -> String:
	return "volume_" + String(bus).to_lower()


static func _read_float(cfg: ConfigFile, section: String, key: String, fallback: float) -> float:
	var value: Variant = cfg.get_value(section, key, fallback)
	return float(value) if _is_number(value) else fallback


static func _read_bool(cfg: ConfigFile, section: String, key: String, fallback: bool) -> bool:
	var value: Variant = cfg.get_value(section, key, fallback)
	return value if value is bool else fallback


static func _sanitize_seats(seats: Array) -> Array[Dictionary]:
	var clean: Array[Dictionary] = []
	for entry: Variant in seats:
		if not entry is Dictionary or clean.size() >= MAX_SEATS:
			continue
		var seat := entry as Dictionary
		var color: Variant = seat.get("color_index")
		var level: Variant = seat.get("bot_level")
		var handicap: Variant = seat.get("handicap")
		var kind := str(seat.get("kind", "human"))
		clean.append({
			"name": str(seat.get("name", "")).strip_edges(),
			"color_index": int(color) if _is_number(color) else clean.size(),
			"kind": kind if kind in SEAT_KINDS else "human",
			"bot_level": int(level) if _is_number(level) else 1,
			"handicap": int(handicap) if _is_number(handicap) else 0,
		})
	return clean


static func _is_number(value: Variant) -> bool:
	return value is int or value is float


static func _sanitize_identity(v: Variant) -> Dictionary:
	var d: Dictionary = v if v is Dictionary else {}
	var n := str(d.get("name", "")).strip_edges().left(14)
	return {"name": n, "color": maxi(str(d.get("color", 0)).to_int(), 0)} if n != "" else {}
