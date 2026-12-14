extends GutTest
## Settings persistence, sanitizing and side effects (on private instances
## pointed at a temporary file, never the player's settings).

const SettingsScript := preload("res://session/settings.gd")
const PATH := "user://test_settings.cfg"

var _bus_db: Dictionary[StringName, float] = {}
var _bus_mute: Dictionary[StringName, bool] = {}


func before_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	for bus: StringName in SettingsScript.VOLUME_BUSES:
		var index := AudioServer.get_bus_index(bus)
		_bus_db[bus] = AudioServer.get_bus_volume_db(index)
		_bus_mute[bus] = AudioServer.is_bus_mute(index)


func after_each() -> void:
	for bus: StringName in SettingsScript.VOLUME_BUSES:
		var index := AudioServer.get_bus_index(bus)
		AudioServer.set_bus_volume_db(index, _bus_db[bus])
		AudioServer.set_bus_mute(index, _bus_mute[bus])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func _fresh() -> Node:
	var settings: Node = autofree(SettingsScript.new())
	settings.load_settings(PATH)
	return settings


func test_defaults_when_file_missing() -> void:
	var s := _fresh()
	assert_eq(s.anim_speed, SettingsScript.ANIM_NORMAL)
	assert_false(s.fullscreen)
	assert_true(s.show_hints)
	assert_eq(s.noray_server, "")
	assert_eq(s.last_seats, [] as Array[Dictionary])
	assert_eq(s.online_identity, {})
	for bus: StringName in SettingsScript.VOLUME_BUSES:
		assert_eq(s.get_volume(bus), SettingsScript.DEFAULT_VOLUMES[bus], "default volume %s" % bus)


func test_round_trip_through_disk() -> void:
	var s := _fresh()
	s.set_volume(&"Music", 0.25)
	s.set_volume(&"Ambience", 0.0)
	s.anim_speed = SettingsScript.ANIM_FAST
	s.fullscreen = true
	s.show_hints = false
	s.noray_server = "  relay.example.org:8890 "
	s.last_seats = [
		{"name": "Léa", "color_index": 2, "kind": "human", "bot_level": 1},
		{"name": "Bot", "color_index": 4, "kind": "bot", "bot_level": 3},
	] as Array[Dictionary]
	s.online_identity = {"name": "  Zoé ", "color": 5}
	assert_eq(s.save(), OK)

	var loaded := _fresh()
	assert_almost_eq(loaded.get_volume(&"Music"), 0.25, 0.0001)
	assert_eq(loaded.get_volume(&"Ambience"), 0.0)
	assert_almost_eq(loaded.anim_speed, 1.6, 0.0001)
	assert_true(loaded.fullscreen)
	assert_false(loaded.show_hints)
	assert_eq(loaded.noray_server, "relay.example.org:8890")
	assert_eq(loaded.last_seats.size(), 2)
	assert_eq(loaded.last_seats[0]["name"], "Léa")
	assert_eq(loaded.last_seats[1]["kind"], "bot")
	assert_eq(loaded.last_seats[1]["bot_level"], 3)
	assert_eq(loaded.online_identity, {"name": "Zoé", "color": 5})


func test_malformed_file_falls_back_to_sane_values() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "volume_sfx", 7.0)
	cfg.set_value("audio", "volume_ui", "loud")
	cfg.set_value("display", "anim_speed", -3)
	cfg.set_value("display", "fullscreen", "yes")
	cfg.set_value("net", "noray_server", 42)
	cfg.set_value("net", "online_identity", {"name": "   ", "color": 3})
	cfg.set_value("players", "last_seats", [
		"junk", {"name": 5, "kind": "alien", "color_index": "x"}, {}, {}, {}, {}, {}, {},
	])
	cfg.save(PATH)
	var s := _fresh()
	assert_eq(s.get_volume(&"Sfx"), 1.0, "clamped")
	assert_eq(s.get_volume(&"Ui"), SettingsScript.DEFAULT_VOLUMES[&"Ui"], "wrong type -> default")
	assert_eq(s.anim_speed, 0.0, "negative clamped to instant")
	assert_false(s.fullscreen)
	assert_eq(s.noray_server, "")
	assert_eq(s.online_identity, {}, "blank name -> no saved identity")
	var seats: Array[Dictionary] = s.last_seats
	assert_eq(seats.size(), SettingsScript.MAX_SEATS)
	assert_eq(seats[0], {"name": "5", "color_index": 0, "kind": "human", "bot_level": 1, "handicap": 0})


func test_changed_signal_only_on_real_change() -> void:
	var s := _fresh()
	watch_signals(s)
	s.show_hints = true  # unchanged
	assert_signal_not_emitted(s, "changed")
	s.set_volume(&"Sfx", 0.5)
	assert_signal_emitted_with_parameters(s, "changed", [&"volume_sfx"])
	s.anim_speed = SettingsScript.ANIM_INSTANT
	assert_signal_emitted_with_parameters(s, "changed", [&"anim_speed"])
	assert_signal_emit_count(s, "changed", 2)


func test_volume_drives_bus_and_mutes_at_zero() -> void:
	var s := _fresh()
	var index := AudioServer.get_bus_index(&"Sfx")
	var base := AudioServer.get_bus_volume_db(index)
	s.set_volume(&"Sfx", 0.5)
	assert_almost_eq(AudioServer.get_bus_volume_db(index), base + linear_to_db(0.5), 0.01)
	assert_false(AudioServer.is_bus_mute(index))
	s.set_volume(&"Sfx", 0.0)
	assert_true(AudioServer.is_bus_mute(index))
	s.set_volume(&"Sfx", 1.0)
	assert_almost_eq(AudioServer.get_bus_volume_db(index), base, 0.01)
	assert_false(AudioServer.is_bus_mute(index))


func test_scaled_duration() -> void:
	var s := _fresh()
	assert_almost_eq(s.scaled_duration(1.6), 1.6, 0.0001)
	s.anim_speed = SettingsScript.ANIM_FAST
	assert_almost_eq(s.scaled_duration(1.6), 1.0, 0.0001)
	s.anim_speed = SettingsScript.ANIM_INSTANT
	assert_true(s.is_instant())
	assert_eq(s.scaled_duration(1.6), 0.0)
