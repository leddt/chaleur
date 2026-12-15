extends GutTest
## Setup screen model: seats, colours, validation, RaceConfig / SeatInfo
## building, Settings.last_seats round trip, and that Session accepts it.

const SetupModel := preload("res://ui/screens/common/setup_model.gd")
const Fixture := preload("res://tests/unit/session/session_fixture.gd")


func _model(last: Array = []) -> SetupModel:
	var m := SetupModel.new()
	m.load_seats(last)
	m.set_track("limoilou", 2)
	return m


func test_default_seats_one_human_three_bots() -> void:
	var m := _model()
	assert_eq(m.seats.size(), 4)
	assert_eq(m.human_count(), 1)
	assert_eq(m.validate(), "")
	var colors := m.seats.map(func(s: Dictionary) -> int: return int(s["color_index"]))
	assert_eq(colors, [0, 1, 2, 3])


func test_add_until_full_then_refuse() -> void:
	var m := _model()
	assert_true(m.add_seat())
	assert_true(m.add_seat())
	assert_false(m.add_seat(), "6 seats max")
	assert_eq(m.seats.size(), 6)
	var colors := {}
	var names := {}
	for s in m.seats:
		colors[int(s["color_index"])] = true
		names[str(s["name"])] = true
	assert_eq(colors.size(), 6, "unique colours")
	assert_eq(names.size(), 6, "unique default names")


func test_remove_keeps_one_seat() -> void:
	var m := _model([{"name": "Solo", "kind": "human", "color_index": 2, "bot_level": 1}])
	assert_eq(m.seats.size(), 1)
	assert_false(m.remove_seat(0))
	assert_true(m.add_seat())
	assert_eq(m.seats[1]["kind"], "bot", "a computer joins a human")
	assert_true(m.remove_seat(0))
	assert_eq(m.seats[0]["kind"], "bot")


func test_cycle_color_skips_used_colours() -> void:
	var m := _model()
	var c := m.cycle_color(0)
	assert_eq(c, 4, "0 → next unused (1, 2, 3 taken)")
	for s in range(1, m.seats.size()):
		assert_ne(int(m.seats[s]["color_index"]), c)


func test_last_seats_with_clashing_colours_are_fixed() -> void:
	var m := _model([
		{"name": "A", "kind": "human", "color_index": 1, "bot_level": 1},
		{"name": "B", "kind": "bot", "color_index": 1, "bot_level": 2},
	])
	assert_ne(m.seats[0]["color_index"], m.seats[1]["color_index"])
	assert_eq(m.seats[1]["bot_level"], 2)


func test_validation_messages() -> void:
	var m := _model()
	m.set_seat(1, "name", "  ")
	assert_eq(m.validate(), Txt.UI.setup_error_name_empty(2))
	m.set_seat(1, "name", "léa")
	assert_eq(m.validate(), Txt.UI.setup_error_name_twice("léa"))
	m.set_seat(1, "name", "Max")
	m.garage_mode = "draft"
	m.pool_regular = false
	assert_eq(m.validate(), Txt.reason(&"garage_pool"))
	m.garage_mode = "quick"
	assert_eq(m.validate(), "", "quick start ignores the pools")
	m.seed_text = "abc"
	assert_eq(m.validate(), Txt.UI.SETUP_ERROR_SEED)
	m.seed_text = "1234"
	assert_eq(m.validate(), "")
	for msg: String in [Txt.UI.setup_error_name_empty(2), Txt.UI.SETUP_ERROR_SEED]:
		assert_false(msg.contains("{"), msg)


func test_build_config_and_seats() -> void:
	var m := _model()
	m.laps = 3
	m.seed_text = "777"
	m.garage_mode = "draft"
	m.pool_advanced = true
	m.set_seat(2, "handicap", 2)
	m.set_seat(1, "bot_level", SeatInfo.AGGRESSIVE)
	var cfg := m.build_config()
	assert_eq(cfg.players.size(), 4)
	assert_eq(cfg.handicap_of(2), 2)
	assert_eq(cfg.laps, 3)
	assert_eq(cfg.seed, 777)
	assert_eq(cfg.garage, {"enabled": true, "regular": true, "advanced": true, "quick_start": false})
	var seats := m.build_seats()
	assert_true(seats[0].is_human())
	assert_true(seats[1].is_bot())
	assert_eq(seats[1].bot_level, SeatInfo.AGGRESSIVE)
	assert_eq(seats[2].color_index, 2)
	m.seed_text = ""
	assert_eq(m.build_config(42).seed, 42, "random seed when none typed")
	m.garage_mode = "off"
	assert_false(m.build_config().garage_enabled())


func test_last_seats_round_trip() -> void:
	var m := _model()
	m.add_seat()
	m.set_seat(4, "kind", "human")
	var saved := Settings._sanitize_seats(m.to_last_seats())
	var again := _model(saved)
	assert_eq(again.seats.size(), 5)
	for i in 5:
		for key: String in ["name", "color_index", "kind", "bot_level"]:
			assert_eq(again.seats[i][key], m.seats[i][key], "%d %s" % [i, key])


func test_session_accepts_the_setup() -> void:
	var s := Fixture.make_session(self)
	var m := _model()
	m.garage_mode = "draft"
	m.set_seat(3, "handicap", 1)
	assert_true(s.start_local(m.build_config(5), m.track_id, m.build_seats()), s.last_error)
	assert_eq(s.entry_route(), &"garage")
	assert_eq(s.config().handicap_of(3), 1)
	assert_eq(s.names()[0], "Léa")
	s.abandon()
	m.garage_mode = "quick"
	m.laps = 1
	assert_true(s.start_local(m.build_config(6), m.track_id, m.build_seats()))
	assert_eq(s.entry_route(), &"race")
	assert_eq(s.config().laps, 1)
	s.abandon()
