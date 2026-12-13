extends GutTest
## The Net facade (net.gd): two instances with their own Session nodes over
## ENet on 127.0.0.1 (no UPnP / public IP lookup), share codes, text keys.

const NetScript := preload("res://net/net.gd")
const SessionFixture := preload("res://tests/unit/session/session_fixture.gd")

var host: Node
var client: Node


func _make(player_name: String, color: int) -> Node:
	var n: Node = NetScript.new()
	n.session = SessionFixture.make_session(self)
	n.lookup_hints = false
	n.player_name = player_name
	n.color_index = color
	add_child_autofree(n)
	return n


func before_each() -> void:
	host = _make("Hôte", 0)
	client = _make("Léa", 0)


func after_each() -> void:
	client.leave()
	host.leave()


func test_host_join_lobby_start_and_leave() -> void:
	var port := 45000 + randi() % 900
	assert_eq(host.host(port), OK)
	assert_true(host.is_host())
	var seen: Array = []
	client.lobby_changed.connect(func(v: Dictionary) -> void: seen.append(v))
	assert_eq(await client.join("127.0.0.1", port), OK)
	assert_true(client.is_client())
	assert_eq(client.my_seat(), 1, "default lobby: host human + one remote seat")
	assert_eq(client.status, "connected")
	await wait_until(func() -> bool: return not seen.is_empty(), 2.0)
	assert_eq(client.lobby()["seats"][1]["name"], "Léa")
	assert_eq(client.lobby()["seats"][1]["color_index"], 1)
	assert_eq(host.start_match(), "not_ready")
	assert_eq(client.start_match(), "not_host")
	client.set_ready(true)
	await wait_until(func() -> bool: return host.lobby()["seats"][1]["ready"], 2.0)
	var started := [false]
	client.match_started.connect(func() -> void: started[0] = true)
	assert_eq(host.start_match(), "")
	await wait_until(func() -> bool: return started[0], 2.0)
	assert_true(client.session.is_client())
	assert_eq(client.session.entry_route(), &"race")
	var why := [""]
	client.failed.connect(func(k: String) -> void: why[0] = k)
	host.leave()
	await wait_until(func() -> bool: return why[0] != "", 3.0)
	assert_eq(why[0], "host_left", "the host says goodbye before closing")
	assert_false(client.is_online())
	assert_false(client.session.has_match(), "client back to the menu")


func test_join_refused_when_full() -> void:
	var port := 45000 + randi() % 900
	assert_eq(host.host(port), OK)
	assert_eq(host.set_seats([SeatInfo.human("Hôte", 0), SeatInfo.bot("Max", 1)] as Array[SeatInfo]), "")
	var why := [""]
	client.failed.connect(func(k: String) -> void: why[0] = k)
	assert_eq(await client.join("127.0.0.1", port), FAILED)
	assert_eq(why[0], "lobby_full")
	assert_false(client.is_online())


func test_bad_address_and_codes() -> void:
	var why := [""]
	client.failed.connect(func(k: String) -> void: why[0] = k)
	assert_eq(await client.join("", 7777), ERR_INVALID_PARAMETER)
	assert_eq(why[0], "address_invalid")
	assert_eq(await client.join_noray("pas un code"), ERR_INVALID_PARAMETER)
	assert_eq(why[0], "share_code_invalid")
	assert_eq(NetScript.parse_share_code("noray.example.org:Ab3xYz"), {"host": "noray.example.org", "oid": "Ab3xYz"})
	assert_eq(NetScript.parse_share_code("192.168.1.10:7777"), {})
	assert_eq(NetScript.parse_share_code(":abc"), {})
	assert_eq(host.start_match(), "not_host")


func test_every_key_has_french_text() -> void:
	var keys: Array[String] = ["version_mismatch", "bad_hello", "bad_name", "lobby_full", "match_running",
		"host_lost", "connection_failed", "connect_timeout", "address_invalid", "port_in_use",
		"share_code_invalid", "noray_missing", "noray_unreachable", "noray_register", "noray_timeout",
		"noray_lost", "bind_failed", "handshake_failed", "not_host", "seats_open", "not_ready",
		"seat_taken", "player_count", "track", "garage_pool", "bad_message"]
	for k in keys:
		assert_true(Txt.Net.has_error(k), k)
	for k: String in ["not_your_seat", "not_connected", "sent"]:
		assert_true(Txt.has_reason(k), k)
	assert_eq(Txt.Net.status("connected"), "Connecté")
	var lines := Txt.Net.share_lines({"code": "", "public": "1.2.3.4:7777", "lan": ["192.168.0.2:7777"],
			"upnp": "upnp_ok", "upnp_args": {"port": 7777, "address": "1.2.3.4:7777"}})
	assert_eq(lines.size(), 3)
	assert_false(" ".join(lines).contains("{"))
	assert_eq(Txt.Net.share_lines({"code": "srv:abc"})[0], "Code de la partie : srv:abc")


func test_lobby_track_preview_for_builtin_and_player_tracks() -> void:
	var scratch := "user://test_tracks_net_autoload"
	TrackLibrary.user_dir = scratch
	TrackLibrary.clear_cache()
	var track_id := TrackLibrary.save_user(TrackLibrary.read_document("limoilou"), "Aperçu")
	var port := 45900 + randi() % 90
	assert_null(client.lobby_track(), "offline: no track")
	assert_eq(host.host(port), OK)
	assert_eq(host.set_race(track_id, 0, {"enabled": false}), "")
	assert_eq(host.lobby_track().id, track_id)
	assert_eq(await client.join("127.0.0.1", port), OK)
	await wait_until(func() -> bool: return client.lobby().get("track_id") == track_id, 2.0)
	DirAccess.remove_absolute(TrackLibrary.path_for(track_id))
	TrackLibrary.clear_cache()
	var preview: TrackModel = client.lobby_track()
	assert_not_null(preview, "built from the lobby document, no file needed")
	assert_eq(preview.name, "Aperçu")
	assert_same(client.lobby_track(), preview, "cached while unchanged")
	assert_eq(host.set_race("orsainville", 0, {"enabled": false}), "")
	await wait_until(func() -> bool: return client.lobby().get("track_id") == "orsainville", 2.0)
	assert_eq(client.lobby_track().id, "orsainville")
	assert_eq(client.set_race("limoilou", 0, {}), "not_host")
	DirAccess.remove_absolute(scratch)
	TrackLibrary.user_dir = TrackLibrary.USER_DIR
	TrackLibrary.clear_cache()
