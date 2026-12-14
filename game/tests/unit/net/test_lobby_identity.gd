extends GutTest
## Unified driver setup, net side (DESIGN §17): the client `identity` message
## (shape, host validation: name cleanup, free colour, lobby only), colour
## clashes in host seat lists, garage cleanup, and host settings (levels,
## handicaps, card sets) carried to a client's lobby view over ENet.

const NetProtocol := preload("res://net/net_protocol.gd")
const LobbyModel := preload("res://net/lobby_model.gd")
const NetScript := preload("res://net/net.gd")
const SessionFixture := preload("res://tests/unit/session/session_fixture.gd")
const TOKEN_A := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const TOKEN_B := "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"


func _remote() -> SeatInfo:
	return SeatInfo.make("", 0, SeatInfo.Kind.REMOTE)


func _lobby() -> LobbyModel:
	var lobby := LobbyModel.new()
	lobby.set_seats([SeatInfo.human("Hôte", 0), _remote(), SeatInfo.bot("Max", 2), _remote()] as Array[SeatInfo])
	lobby.claim(10, "Léa", 4, TOKEN_A)
	lobby.claim(11, "Inès", 5, TOKEN_B)
	return lobby


func _net(player_name: String, color: int) -> Node:
	var n: Node = NetScript.new()
	n.session = SessionFixture.make_session(self)
	n.lookup_hints = false
	n.player_name = player_name
	n.color_index = color
	add_child_autofree(n)
	return n


func test_identity_message_shape() -> void:
	assert_eq(NetProtocol.check_from_client({"t": "identity", "name": "Léa", "color": 2}), "")
	for bad: Dictionary in [{"t": "identity", "name": "Léa"}, {"t": "identity", "name": 3, "color": 2},
			{"t": "identity", "name": "Léa", "color": "2"}, {"t": "identity", "name": "Léa", "color": 2, "x": 1}]:
		assert_eq(NetProtocol.check_from_client(bad), "bad_message", str(bad))
	assert_eq(NetProtocol.PROTOCOL_VERSION, 3, "wire change: identity message")


func test_host_validates_identity() -> void:
	var lobby := _lobby()
	assert_eq(lobby.set_identity(10, "  Léa\u0007 B.  ", 1), "")
	assert_eq(lobby.slots[1]["name"], "Léa B.", "trimmed, control characters dropped")
	assert_eq(lobby.slots[1]["color_index"], 1)
	assert_eq(lobby.set_identity(10, "Léa B.", 1), "same")
	assert_eq(lobby.set_identity(10, "   ", 3), "bad_name")
	assert_eq(lobby.set_identity(10, "Léa", 2), "color_taken", "Max's colour")
	assert_eq(lobby.set_identity(10, "Léa", 5), "color_taken", "Inès's colour")
	assert_eq(lobby.set_identity(10, "Léa", 9), "color_taken", "outside the palette")
	assert_eq(lobby.set_identity(10, "max", 3), "name_taken", "the computer's name, case ignored")
	assert_eq(lobby.set_identity(10, "Inès", 3), "name_taken")
	assert_eq(lobby.set_identity(99, "Zoé", 3), "not_registered")
	assert_eq(lobby.slots[1]["name"], "Léa B.", "refusals change nothing")
	lobby.in_race = true
	assert_eq(lobby.set_identity(10, "Autre", 3), "match_running")


func test_two_drivers_one_name_block_the_start() -> void:
	var lobby := _lobby()
	lobby.set_ready(10, true)
	lobby.set_ready(11, true)
	assert_eq(lobby.can_start(), "")
	lobby.set_seats([SeatInfo.human("Hôte", 0), _remote(), SeatInfo.bot("léa", 2), _remote()] as Array[SeatInfo])
	assert_eq(lobby.can_start(), "name_taken", "a computer called like a seated player (hello / host seats)")
	assert_ne(Txt.Net.error("name_taken"), Txt.Net.GENERIC_ERROR)
	assert_ne(Txt.Net.error("color_taken"), Txt.Net.GENERIC_ERROR)


func test_seat_lists_never_share_a_colour() -> void:
	var lobby := _lobby()
	# The host gives its bot the colour a seated player holds: the bot moves.
	assert_eq(lobby.set_seats([SeatInfo.human("Hôte", 0), _remote(), SeatInfo.bot("Max", 4), _remote(),
			SeatInfo.bot("Zoé", 0)] as Array[SeatInfo]), "")
	assert_eq(lobby.slots[1]["color_index"], 4, "the player keeps its colour")
	assert_ne(lobby.slots[2]["color_index"], 4)
	assert_ne(lobby.slots[4]["color_index"], 0, "a later seat moves, the earlier one stays")
	var colors: Array[int] = []
	for s in lobby.slots:
		assert_false(int(s["color_index"]) in colors, "unique colours")
		colors.append(int(s["color_index"]))


func test_garage_keeps_only_known_flags() -> void:
	var g := NetProtocol.clean_garage({"enabled": true, "advanced": true, "regular": false, "junk": [1, 2], "quick_start": "yes"})
	assert_eq(g, {"enabled": true, "regular": false, "advanced": true, "quick_start": false})
	assert_true(bool(NetProtocol.clean_garage({"enabled": false})["regular"]), "regular cards by default")


func test_host_settings_and_client_identity_over_enet() -> void:
	var host := _net("Hôte", 0)
	var client := _net("Léa", 0)
	var port := 44000 + randi() % 900
	assert_eq(host.host(port), OK)
	assert_eq(await client.join("127.0.0.1", port), OK)
	assert_eq(host.set_seats([SeatInfo.human("Hôte", 0), _remote(), SeatInfo.bot("Max", 2, SeatInfo.AGGRESSIVE)] as Array[SeatInfo],
			[1, 2, 0] as Array[int]), "")
	assert_eq(host.set_race("limoilou", 2, {"enabled": true, "regular": false, "advanced": true}), "")
	await wait_until(func() -> bool: return client.lobby().get("seats", []).size() == 3, 2.0)
	var seats: Array = client.lobby()["seats"]
	assert_eq(int(seats[0]["handicap"]), 1)
	assert_eq(int(seats[1]["handicap"]), 2, "the client's own handicap")
	assert_eq(int(seats[2]["bot_level"]), SeatInfo.AGGRESSIVE)
	assert_true(bool(client.lobby()["garage"]["advanced"]))
	assert_false(bool(client.lobby()["garage"]["regular"]))
	assert_eq(client.set_identity("  Léa B. ", 3), "")
	await wait_until(func() -> bool: return host.lobby()["seats"][1]["name"] == "Léa B.", 2.0)
	assert_eq(int(host.lobby()["seats"][1]["color_index"]), 3)
	await wait_until(func() -> bool: return client.lobby()["seats"][1]["name"] == "Léa B.", 2.0)
	assert_eq(client.player_name, "Léa B.", "a later rejoin says hello with the new name")
	var refusals: Array[String] = []
	client.identity_refused.connect(func(k: String) -> void: refusals.append(k))
	assert_eq(client.set_identity("Léa B.", 2), "")   # Max's colour: refused
	assert_eq(client.color_index, 2, "sent")
	await wait_until(func() -> bool: return refusals.size() == 1, 2.0)
	assert_eq(refusals, ["color_taken"] as Array[String], "the client learns why")
	assert_eq(int(host.lobby()["seats"][1]["color_index"]), 3)
	assert_eq(int(client.lobby()["seats"][1]["color_index"]), 3, "the host's values come back")
	assert_eq(client.color_index, 3, "Net follows the host's view, not the refused colour")
	assert_eq(client.set_identity("MAX", 3), "")
	await wait_until(func() -> bool: return refusals.size() == 2, 2.0)
	assert_eq(refusals[1], "name_taken")
	assert_eq(client.player_name, "Léa B.")
	assert_eq(client.set_identity("  ", 1), "name_empty")
	assert_eq(host.set_identity("Hôte", 1), "not_client")
	client.leave()
	host.leave()
