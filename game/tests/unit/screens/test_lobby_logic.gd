extends GutTest
## Online lobby helpers (ui/screens/online/lobby_logic.gd): join text parsing,
## host seat edits from a lobby view, the "Lancer" blocker, Garage modes.

const Logic := preload("res://ui/screens/online/lobby_logic.gd")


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
	var seats := Logic.seats_of(view)
	assert_eq(seats.size(), 4)
	assert_true(seats[1].is_remote())
	assert_true(seats[2].is_bot())
	assert_eq(Logic.handicaps_of(view), [0, 1, 0, 0] as Array[int])
	var more := Logic.with_bot(view)
	assert_eq(more.size(), 5)
	assert_true(more[4].is_bot())
	assert_eq(more[4].color_index, 3, "open seat colours are free")
	assert_false(more[4].name.to_lower() in ["léa", "max", "zoé"])
	assert_true(Logic.with_remote(view)[4].is_remote())
	var fewer := Logic.without(view, 2)
	assert_eq(fewer.size(), 3)
	assert_eq(fewer[2].name, "")
	assert_true(Logic.without(view, 0).is_empty(), "the host's own seat stays")
	assert_eq(Logic.with_next_level(view, 2)[2].bot_level, 1)
	assert_true(Logic.with_next_level(view, 1).is_empty(), "only computers have a level")
	var full := view.duplicate(true)
	full["seats"].append_array([view["seats"][2], view["seats"][2]])
	assert_true(Logic.with_bot(full).is_empty())


func test_start_blocker_names_the_problem() -> void:
	var view := _view()
	assert_eq(Logic.start_blocker(view), Txt.Net.start_blocker("not_ready", "Max"), "first remote seat first")
	view["seats"][1]["ready"] = true
	assert_eq(Logic.start_blocker(view), Txt.Net.start_blocker("open", ""))
	view["seats"].remove_at(3)
	assert_eq(Logic.start_blocker(view), "")
	view["seats"][1]["connected"] = false
	assert_string_contains(Logic.start_blocker(view), "Max")


func test_garage_modes_and_labels() -> void:
	for mode: String in Logic.GARAGE_MODES:
		assert_eq(Logic.garage_mode(Logic.garage_of(mode)), mode)
	assert_eq(Logic.garage_name("draft"), Txt.UI.GARAGE_DRAFT)
	assert_eq(Logic.laps_of({"track_id": "limoilou", "laps": 2}), 2)
	assert_gt(Logic.laps_of({"track_id": "limoilou", "laps": 0}), 0)
	var view := _view()
	assert_eq(Logic.kind_label(view["seats"][0]), Txt.Net.KIND_LOCAL)
	assert_eq(Logic.kind_label(view["seats"][0], false), Txt.Net.KIND_REMOTE, "the host's human seen by a client")
	assert_eq(Logic.kind_label(view["seats"][2]), Txt.UI.bot_label(0))
	assert_eq(Logic.kind_label(view["seats"][3]), Txt.Net.OPEN_SEAT)
	assert_eq(Logic.my_seat(view, true, -1), 0)
	assert_eq(Logic.my_seat(view, false, 1), 1)


func test_texts_are_french_sentences() -> void:
	assert_eq(Txt.Net.waiting_remote(["Inès"]), "En attente d'Inès…")
	assert_eq(Txt.Net.waiting_remote(["Léa", "Max"]), "En attente de Léa et Max…")
	assert_true(Txt.Net.has_error("kicked"))
	assert_true(Txt.Net.has_error("name_empty"))
	assert_eq(Txt.Net.race_summary("Limoilou", 1, "Repêchage"), "Limoilou · 1 tour · Repêchage")


func test_identity_and_connected_players() -> void:
	assert_eq(Logic.connected_players(_view()), 1)
	assert_eq(Logic.default_identity("Max", 3, []), {"name": "Max", "color": 3})
	var last: Array = [{"name": "Robot", "kind": "bot", "color_index": 1}, {"name": " Inès ", "kind": "human", "color_index": 4}]
	assert_eq(Logic.default_identity("", 0, last), {"name": "Inès", "color": 4})
	assert_eq(Logic.default_identity("", 0, []), {"name": Txt.UI.default_name(0), "color": 0})
	var saved := {"name": "Zoé", "color": 5}
	assert_eq(Logic.default_identity("", 0, last, saved), saved, "saved online identity beats the local setup")
	assert_eq(Logic.default_identity("Max", 3, last, saved), {"name": "Max", "color": 3}, "this run's identity wins")
