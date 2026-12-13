extends GutTest
## Lobby protocol validation (net_protocol.gd) and command shapes
## (session/command_guard.gd, session/match_wire.gd).

const NetProtocol := preload("res://net/net_protocol.gd")
const CommandGuard := preload("res://session/command_guard.gd")
const MatchWire := preload("res://session/match_wire.gd")
const LobbyModel := preload("res://net/lobby_model.gd")


func _hello() -> Dictionary:
	return NetProtocol.hello("Léa", 2, NetProtocol.new_token())


func test_hello_ok() -> void:
	assert_eq(NetProtocol.check_hello(_hello()), "")
	assert_eq(NetProtocol.new_token().length(), 32)


func test_hello_version_mismatch() -> void:
	var h := _hello()
	h["v"] = NetProtocol.PROTOCOL_VERSION + 1
	assert_eq(NetProtocol.check_hello(h), "version_mismatch")
	h["v"] = "1"
	assert_eq(NetProtocol.check_hello(h), "version_mismatch")
	h.erase("v")
	assert_eq(NetProtocol.check_hello(h), "version_mismatch")


func test_hello_bad_fields() -> void:
	var cases: Array[Array] = [
		["game", "heat"], ["t", 3], ["token", "short"], ["token", "zz".repeat(10)],
		["token", 12345], ["color", "red"], ["name", 7],
	]
	for c in cases:
		var h := _hello()
		h[c[0]] = c[1]
		assert_eq(NetProtocol.check_hello(h), "bad_hello", "%s" % [c])
	var blank := _hello()
	blank["name"] = "  \t\n "
	assert_eq(NetProtocol.check_hello(blank), "bad_name")


func test_clean_name_and_color() -> void:
	assert_eq(NetProtocol.clean_name("  Léa\u0007 la rapide de Limoilou  "), "Léa la rapide de Lim")
	assert_eq(NetProtocol.clean_color(-3), 0)
	assert_eq(NetProtocol.clean_color(99), NetProtocol.COLOR_COUNT - 1)


func test_client_message_shapes() -> void:
	assert_eq(NetProtocol.check_from_client({"t": "ready", "on": true}), "")
	assert_eq(NetProtocol.check_from_client({"t": "ready", "on": 1}), "bad_message")
	assert_eq(NetProtocol.check_from_client({"t": "ready", "on": true, "x": 1}), "bad_message")
	assert_eq(NetProtocol.check_from_client({"t": "welcome", "seat": 0}), "bad_message")
	assert_eq(NetProtocol.check_from_client(MatchWire.cmd(1, 0, {"type": "boost"})), "")
	assert_eq(NetProtocol.check_from_client({"t": "resync"}), "")


func test_host_message_shapes() -> void:
	assert_eq(NetProtocol.check_from_host({"t": "welcome", "v": 1, "seat": 2}), "")
	assert_eq(NetProtocol.check_from_host({"t": "refuse", "reason": "lobby_full"}), "")
	assert_eq(NetProtocol.check_from_host({"t": "lobby", "lobby": {"seats": "x"}}), "bad_message")
	var lobby := LobbyModel.new()
	lobby.set_seats([SeatInfo.bot("Max", 0), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE)] as Array[SeatInfo])
	assert_eq(NetProtocol.check_from_host({"t": "lobby", "lobby": lobby.public_view()}), "")
	assert_eq(NetProtocol.check_from_host({"t": "batch", "events": [], "sync": {}}), "bad_message")
	assert_eq(NetProtocol.check_from_host({"t": "nope"}), "bad_message")


func test_match_cmd_checks() -> void:
	assert_eq(MatchWire.check_cmd(MatchWire.cmd(1, 0, {"type": "plan", "gear": 2, "cards": ["p0_c01", "p0_c02"]})), "")
	assert_eq(MatchWire.check_cmd(MatchWire.cmd(1, 9, {"type": "boost"})), "unknown_player")
	assert_eq(MatchWire.check_cmd({"t": "cmd", "seq": "1", "p": 0, "cmd": {"type": "boost"}}), "bad_args")
	assert_eq(MatchWire.check_cmd(MatchWire.cmd(1, 0, {"type": "rm -rf"})), "bad_args")


func test_command_guard_accepts_documented_shapes() -> void:
	var good: Array[Dictionary] = [
		{"type": "plan", "gear": 3, "cards": ["a", "b", "c"]}, {"type": "unplan"},
		{"type": "cooldown"}, {"type": "cooldown", "card": "p0_c01"}, {"type": "boost"},
		{"type": "adrenaline"}, {"type": "end_react"}, {"type": "slipstream", "use": false},
		{"type": "slipstream", "use": true, "boost": 1}, {"type": "slipstream", "use": true, "boost": false},
		{"type": "discard", "cards": []}, {"type": "draft_pick", "card": "g_c01"}, {"type": "garage_ready"},
		{"type": "pay_cost", "card": "p0_c30", "symbol": 1}, {"type": "choose_speed", "card": "x", "speed": 4},
		{"type": "use_symbol", "card": "x", "symbol": 0}, {"type": "use_symbol", "card": "x", "symbol": 0, "args": {"on": true}},
		{"type": "use_symbol", "card": "x", "symbol": 0, "args": {"cards": ["y"]}},
		{"type": "direct_play", "card": "x"}, {"type": "direct_play", "card": "x", "speed": 2},
	]
	for cmd in good:
		assert_true(CommandGuard.is_valid(cmd), "%s" % cmd)


func test_command_guard_refuses_bad_shapes() -> void:
	var bad: Array = [
		null, "plan", {}, {"type": 4}, {"type": "plan"}, {"type": "plan", "gear": "3", "cards": []},
		{"type": "plan", "gear": 3, "cards": "abc"}, {"type": "plan", "gear": 3, "cards": [1]},
		{"type": "plan", "gear": 3, "cards": [], "cheat": true}, {"type": "boost", "x": 1},
		{"type": "plan", "gear": 3, "cards": ["a".repeat(100)]},
		{"type": "discard", "cards": range(50).map(func(i: int) -> String: return str(i))},
		{"type": "use_symbol", "card": "x", "symbol": 0, "args": {"cards": [], "evil": {}}},
		{"type": "slipstream", "use": "yes"}, {"type": "pay_cost", "card": "x", "symbol": 1.5},
		{"type": "plan", "gear": 99999999, "cards": []},
	]
	for cmd: Variant in bad:
		assert_false(CommandGuard.is_valid(cmd), "%s" % [cmd])
