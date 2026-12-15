extends GutTest
## Online lobby helpers (ui/screens/online/lobby_logic.gd, lobby_seats.gd):
## join text parsing, host seat edits from a lobby view, the driver table
## rows seen by the host and a client, the "Lancer" blocker, Garage options.

const Logic := preload("res://ui/screens/online/lobby_logic.gd")
const Seats := preload("res://ui/screens/online/lobby_seats.gd")


func _view() -> Dictionary:
	return {"track_id": "limoilou", "laps": 0, "garage": {"enabled": false}, "in_race": false, "seats": [
		{"kind": "human", "name": "Léa", "color_index": 0, "bot_level": 1, "handicap": 0, "ready": true, "open": false, "connected": true},
		{"kind": "remote", "name": "Max", "color_index": 1, "bot_level": 1, "handicap": 1, "ready": false, "open": false, "connected": true},
		{"kind": "bot", "name": "Zoé", "color_index": 2, "bot_level": 0, "handicap": 0, "ready": true, "open": false, "connected": true},
		{"kind": "remote", "name": "", "color_index": 3, "bot_level": 1, "handicap": 0, "ready": false, "open": true, "connected": false},
	]}


func test_join_target_codes_and_addresses() -> void:
	assert_eq(Logic.join_target("noray.example.org:Ab3xYz"), {"kind": "noray", "code": "noray.example.org:Ab3xYz", "port": 8890})
	assert_eq(Logic.join_target(" relay.org:9000:Ab3 "), {"kind": "noray", "code": "relay.org:Ab3", "port": 9000})
	assert_eq(Logic.join_target("192.168.1.10:7777"), {"kind": "direct", "address": "192.168.1.10", "port": 7777})
	assert_eq(Logic.join_target("192.168.1.10"), {"kind": "direct", "address": "192.168.1.10", "port": 7777})
	assert_eq(Logic.join_target("ami.example.org:7800"), {"kind": "direct", "address": "ami.example.org", "port": 7800})
	for bad: String in ["", "   ", "pas un code", ":7777", "host:", ":abc", "a:b:c:d"]:
		assert_eq(Logic.join_target(bad), {}, bad)


func test_noray_server_setting() -> void:
	assert_eq(Logic.noray_server("relay.org"), {"host": "relay.org", "port": 8890})
	assert_eq(Logic.noray_server("relay.org:9000"), {"host": "relay.org", "port": 9000})


func test_seat_edits_keep_indices_and_colors() -> void:
	var view := _view()
	var seats := Seats.seats_of(view)
	assert_eq(seats.size(), 4)
	assert_true(seats[1].is_remote())
	assert_true(seats[2].is_bot())
	assert_eq(Seats.handicaps_of(view), [0, 1, 0, 0] as Array[int])
	var more := Seats.with_seat(view, "bot")
	assert_eq(more.size(), 5)
	assert_true(more[4].is_bot())
	assert_eq(more[4].color_index, 3, "open seat colours are free")
	assert_false(more[4].name.to_lower() in ["léa", "max", "zoé"])
	assert_true(Seats.with_seat(view, "remote")[4].is_remote())
	assert_true(Seats.with_seat(view, "human")[4].is_human(), "a second human on the host's device")
	var fewer := Seats.without(view, 2)
	assert_eq(fewer.size(), 3)
	assert_eq(fewer[2].name, "")
	assert_true(Seats.without(view, 0).is_empty(), "the host's own seat stays")
	assert_eq(Seats.with_level(view, 2, 2)[2].bot_level, 2)
	assert_true(Seats.with_level(view, 1, 2).is_empty(), "only computers have a level")
	assert_true(Seats.with_kind_toggled(view, 2)[2].is_human())
	assert_true(Seats.with_kind_toggled(view, 1).is_empty(), "online players stay online")
	assert_true(Seats.with_kind_toggled(view, 0).is_empty(), "the host stays human")
	assert_eq(Seats.with_name(view, 2, "  Robo  ")[2].name, "Robo")
	assert_true(Seats.with_name(view, 2, "   ").is_empty())
	assert_true(Seats.with_name(view, 1, "Pirate").is_empty(), "a player names itself")
	assert_eq(Seats.with_handicap(view, 3, 5), [0, 1, 0, 2] as Array[int], "clamped")
	assert_eq(Seats.next_color(view, 0), 3, "1 and 2 taken, the open seat's colour is free")
	assert_eq(Seats.with_next_color(view, 2)[2].color_index, 3)
	var full := view.duplicate(true)
	full["seats"].append_array([view["seats"][2], view["seats"][2]])
	assert_true(Seats.with_seat(full, "bot").is_empty())


func test_rows_seen_by_the_host_and_a_client() -> void:
	var view := _view()
	var host := Seats.rows(view, 0, true)
	assert_eq(host.size(), 4)
	assert_eq([host[0]["kind"], host[1]["kind"], host[2]["kind"], host[3]["kind"]], ["human", "remote", "bot", "open"])
	assert_true(host[0]["me"])
	assert_eq(host[0]["tag"], Txt.Net.YOU)
	assert_eq(host[0]["action"], "", "the host's own seat stays")
	assert_false(host[0]["edit_kind"])
	assert_eq(host[1]["action"], "kick")
	assert_false(host[1]["edit_name"], "the player's name is theirs")
	assert_true(host[1]["edit_handicap"])
	assert_eq(host[1]["state"], "not_ready")
	assert_true(host[2]["edit_level"] and host[2]["edit_kind"] and host[2]["edit_name"] and host[2]["edit_color"])
	assert_eq(host[2]["action"], "remove")
	assert_eq(host[3]["state"], "waiting")
	var client := Seats.rows(view, 1, false)
	assert_eq(client[0]["kind"], "remote", "the host's human is on another device")
	assert_eq(client[0]["tag"], Txt.Net.HOST_MARK)
	assert_eq(client[1]["kind"], "human", "own seat: on this device")
	assert_true(client[1]["edit_name"] and client[1]["edit_color"])
	assert_false(client[1]["edit_handicap"] or client[1]["edit_kind"])
	for i in [0, 2, 3]:
		assert_false(client[i]["edit_name"] or client[i]["edit_color"] or client[i]["edit_level"], str(i))
		assert_eq(client[i]["action"], "")


func test_start_blocker_names_the_problem() -> void:
	var view := _view()
	assert_eq(Logic.start_blocker(view), Txt.Net.start_blocker("not_ready", "Max"), "first remote seat first")
	view["seats"][1]["ready"] = true
	assert_eq(Logic.start_blocker(view), Txt.Net.start_blocker("open", ""))
	view["seats"].remove_at(3)
	assert_eq(Logic.start_blocker(view), "")
	view["seats"][1]["connected"] = false
	assert_string_contains(Logic.start_blocker(view), "Max")
	view["seats"][1]["connected"] = true
	view["garage"] = Logic.garage_of("draft", false, false)
	assert_eq(Logic.start_blocker(view), Txt.Net.error("garage_pool"), "a draft needs a card set")


func test_garage_modes_and_labels() -> void:
	for mode: String in Logic.GARAGE_MODES:
		assert_eq(Logic.garage_mode(Logic.garage_of(mode)), mode)
	assert_eq(Logic.garage_of("draft", false, true), {"enabled": true, "regular": false, "advanced": true, "quick_start": false})
	assert_eq(Logic.garage_of("quick", false, true), {"enabled": true, "regular": true, "advanced": false, "quick_start": true},
			"quick start deals regular upgrades, as in the local setup")
	assert_eq(Logic.laps_of({"track_id": "limoilou", "laps": 2}), 2)
	assert_gt(Logic.laps_of({"track_id": "limoilou", "laps": 0}), 0)
	var view := _view()
	assert_eq(Logic.my_seat(view, true, -1), 0)
	assert_eq(Logic.my_seat(view, false, 1), 1)


func test_texts_are_french_sentences() -> void:
	assert_eq(Txt.Net.waiting_remote(["Inès"]), "En attente d'Inès…")
	assert_eq(Txt.Net.waiting_remote(["Léa", "Max"]), "En attente de Léa et Max…")
	assert_true(Txt.Net.has_error("kicked"))
	assert_true(Txt.Net.has_error("name_empty"))


func test_identity_and_connected_players() -> void:
	assert_eq(Logic.connected_players(_view()), 1)
	assert_eq(Logic.default_identity("Max", 3, []), {"name": "Max", "color": 3})
	var last: Array = [{"name": "Robot", "kind": "bot", "color_index": 1}, {"name": " Inès ", "kind": "human", "color_index": 4}]
	assert_eq(Logic.default_identity("", 0, last), {"name": "Inès", "color": 4})
	assert_eq(Logic.default_identity("", 0, []), {"name": Txt.UI.default_name(0), "color": 0})
	var saved := {"name": "Zoé", "color": 5}
	assert_eq(Logic.default_identity("", 0, last, saved), saved, "saved online identity beats the local setup")
	assert_eq(Logic.default_identity("Max", 3, last, saved), {"name": "Max", "color": 3}, "this run's identity wins")


## Review fixes: only seat 0 is « HÔTE » for a client (a second human on the
## host's device is not), a quick second colour click starts from the colour
## already sent, two drivers with one name block the start as locally.
func test_host_tag_pending_colour_and_duplicate_names() -> void:
	var view := _view()
	view["seats"][2] = {"kind": "human", "name": "Paul", "color_index": 2, "bot_level": 1, "handicap": 0,
			"ready": true, "open": false, "connected": true}
	var client := Seats.rows(view, 1, false)
	assert_eq(client[0]["tag"], Txt.Net.HOST_MARK, "seat 0 is the host's own")
	assert_eq(client[2]["tag"], "", "a second human on the host's device is not the host")
	assert_eq(client[2]["kind"], "remote")
	assert_eq(Seats.next_color(view, 1), 3, "2 taken by Paul, the open seat's colour is free")
	assert_eq(Seats.next_color(view, 1, 3), 4, "from the colour already sent, not the view's")
	view["seats"].remove_at(3)
	view["seats"][1]["ready"] = true
	assert_eq(Logic.start_blocker(view), "")
	view["seats"][2]["name"] = "léa"
	assert_eq(Logic.start_blocker(view), Txt.UI.setup_error_name_twice("léa"), "case ignored, local text")
