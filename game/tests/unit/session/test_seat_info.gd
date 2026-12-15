extends GutTest
## SeatInfo serialization and kinds.


func test_round_trip_through_json() -> void:
	var seats: Array[SeatInfo] = [SeatInfo.human("Léa", 2), SeatInfo.bot("Max", 4, SeatInfo.AGGRESSIVE)]
	var json := JSON.stringify(SeatInfo.list_to_dicts(seats))
	var back := SeatInfo.list_from_dicts(JSON.parse_string(json))
	assert_eq(back.size(), 2)
	assert_eq(back[0].name, "Léa")
	assert_eq(back[0].color_index, 2)
	assert_true(back[0].is_human())
	assert_true(back[1].is_bot())
	assert_eq(back[1].bot_level, BotDriver.AGGRESSIVE)
	assert_eq(back[1].kind_key(), "bot")


func test_levels_match_bot_driver_and_clamp() -> void:
	assert_eq(SeatInfo.PRUDENT, BotDriver.PRUDENT)
	assert_eq(SeatInfo.BALANCED, BotDriver.BALANCED)
	assert_eq(SeatInfo.AGGRESSIVE, BotDriver.AGGRESSIVE)
	assert_eq(SeatInfo.bot("X", 0, 9).bot_level, SeatInfo.AGGRESSIVE)


func test_unknown_kind_defaults_to_human_and_remote_parses() -> void:
	assert_true(SeatInfo.from_dict({"name": "A", "kind": "alien"}).is_human())
	assert_true(SeatInfo.from_dict({"name": "B", "kind": "remote"}).is_remote())
	assert_eq(SeatInfo.from_dict({}).name, "")


func test_settings_last_seats_shape_is_compatible() -> void:
	var seat := SeatInfo.bot("Zoé", 3, SeatInfo.PRUDENT)
	var d := seat.to_dict()
	for key in ["name", "color_index", "kind", "bot_level"]:
		assert_true(d.has(key), key)
	assert_eq(SeatInfo.from_dict(d).to_dict(), d)
