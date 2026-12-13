extends GutTest
## Host lobby: seat claims, stable seats, reconnect tokens, colours, start rules.

const LobbyModel := preload("res://net/lobby_model.gd")

const TOKEN_A := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const TOKEN_B := "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const TOKEN_C := "cccccccccccccccccccccccccccccccc"

var lobby: LobbyModel


func _remote() -> SeatInfo:
	return SeatInfo.make("", 0, SeatInfo.Kind.REMOTE)


func before_each() -> void:
	lobby = LobbyModel.new()
	assert_eq(lobby.set_seats([SeatInfo.human("Hôte", 0), _remote(), SeatInfo.bot("Max", 2), _remote()] as Array[SeatInfo]), "")


func test_claims_fill_open_remote_seats_in_order() -> void:
	assert_eq(lobby.claim(10, "Léa", 4, TOKEN_A)["seat"], 1)
	assert_eq(lobby.claim(11, "Inès", 5, TOKEN_B)["seat"], 3)
	var full := lobby.claim(12, "Tard", 1, TOKEN_C)
	assert_eq(full["seat"], -1)
	assert_eq(full["error"], "lobby_full")


func test_colour_preference_avoids_taken_colours() -> void:
	assert_eq(lobby.claim(10, "Léa", 0, TOKEN_A)["seat"], 1)
	assert_eq(lobby.slots[1]["color_index"], 1, "0 is the host's")
	lobby.claim(11, "Inès", 1, TOKEN_B)
	assert_eq(lobby.slots[3]["color_index"], 3, "0, 1, 2 taken")


func test_lobby_leave_reopens_seat_but_others_keep_theirs() -> void:
	lobby.claim(10, "Léa", 4, TOKEN_A)
	lobby.claim(11, "Inès", 5, TOKEN_B)
	assert_eq(lobby.release(10), 1)
	assert_true(lobby.public_view()["seats"][1]["open"])
	assert_eq(lobby.seat_of_peer(11), 3, "Inès keeps seat 3")
	assert_eq(lobby.claim(12, "Noé", 1, TOKEN_C)["seat"], 1)


func test_rejoin_with_token_during_match_gets_same_seat() -> void:
	lobby.claim(10, "Léa", 4, TOKEN_A)
	lobby.claim(11, "Inès", 5, TOKEN_B)
	lobby.in_race = true
	assert_eq(lobby.release(11), 3)
	assert_false(lobby.public_view()["seats"][3]["connected"])
	assert_eq(lobby.claim(20, "X", 0, TOKEN_C)["error"], "match_running")
	var back := lobby.claim(21, "Inès", 0, TOKEN_B)
	assert_eq(back["seat"], 3)
	assert_true(back["rejoin"])
	assert_eq(lobby.peer_of_seat(3), 21)
	assert_eq(lobby.slots[3]["name"], "Inès")


func test_same_token_replaces_stale_peer() -> void:
	lobby.claim(10, "Léa", 4, TOKEN_A)
	var again := lobby.claim(30, "Léa", 4, TOKEN_A)
	assert_eq(again["seat"], 1)
	assert_eq(again["previous"], 10)
	assert_eq(lobby.seat_of_peer(10), -1)


func test_set_seats_cannot_move_held_seats() -> void:
	lobby.claim(10, "Léa", 4, TOKEN_A)
	assert_eq(lobby.set_seats([SeatInfo.human("Hôte", 0), SeatInfo.bot("B", 1)] as Array[SeatInfo]), "seat_taken")
	assert_eq(lobby.set_seats([SeatInfo.human("Hôte", 0)] as Array[SeatInfo]), "seat_taken")
	assert_eq(lobby.set_seats([SeatInfo.bot("A", 2), _remote(), _remote(), _remote()] as Array[SeatInfo]), "")
	assert_eq(lobby.seat_of_peer(10), 1)
	assert_eq(lobby.slots[1]["name"], "Léa")


func test_can_start_needs_every_remote_seat_ready() -> void:
	assert_eq(lobby.can_start(), "seats_open")
	lobby.claim(10, "Léa", 4, TOKEN_A)
	lobby.claim(11, "Inès", 5, TOKEN_B)
	assert_eq(lobby.can_start(), "not_ready")
	lobby.set_ready(10, true)
	lobby.set_ready(11, true)
	assert_eq(lobby.can_start(), "")
	var infos := lobby.seat_infos()
	assert_eq(infos.size(), 4)
	assert_true(infos[1].is_remote())
	assert_eq(infos[1].name, "Léa")
	assert_eq(lobby.seat_peers(), {1: 10, 3: 11})


func test_public_view_hides_tokens_and_peers() -> void:
	lobby.claim(10, "Léa", 4, TOKEN_A)
	var text := var_to_str(lobby.public_view())
	assert_false(text.contains(TOKEN_A))
	assert_false(text.contains("peer"))
	assert_false(text.contains("seed"))


func test_end_race_reopens_gone_players() -> void:
	lobby.claim(10, "Léa", 4, TOKEN_A)
	lobby.claim(11, "Inès", 5, TOKEN_B)
	lobby.set_ready(10, true)
	lobby.in_race = true
	lobby.release(11)
	lobby.end_race()
	assert_false(lobby.in_race)
	assert_true(lobby.public_view()["seats"][3]["open"])
	assert_false(lobby.slots[1]["ready"])
	assert_eq(lobby.seat_of_peer(10), 1)
