extends GutTest
## MatchStats accumulation from events.

const MatchStats := preload("res://session/match_stats.gd")


func test_counts_from_events() -> void:
	var m := MatchStats.new(2)
	m.add_events([
		{"type": "heat_paid", "p": 0, "amount": 2, "cause": "corner"},
		{"type": "heat_paid", "p": 0, "amount": 1, "cause": "boost"},
		{"type": "heat_paid", "p": 1, "amount": 1, "cause": "shift"},
		{"type": "cooldown", "p": 0, "amount": 1},
		{"type": "spin_out", "p": 1, "stress": 2},
		{"type": "slipstream", "p": 0, "used": true, "distance": 2},
		{"type": "slipstream", "p": 1, "used": false},
		{"type": "adrenaline_used", "p": 1},
		{"type": "speed_total", "p": 0, "speed": 9},
		{"type": "speed_total", "p": 0, "speed": 7},
		{"type": "corner", "p": 0, "ok": true, "heat_paid": 0},
		{"type": "corner", "p": 0, "ok": true, "heat_paid": 2},
		{"type": "corner", "p": 1, "ok": false, "heat_paid": 0},
		{"type": "blocked", "p": 1},
		{"type": "move", "p": 0, "from": {"progress": 2}, "to": {"progress": 9}, "cause": "reveal"},
		{"type": "move", "p": 1, "from": {"progress": 9}, "to": {"progress": 4}, "cause": "spin_out"},
		{"type": "symbol_used", "p": 1, "kind": "scrap"},
		{"type": "race_started"},
		{"type": "heat_paid", "p": 7, "amount": 3},
	])
	var a := m.of(0)
	var b := m.of(1)
	assert_eq(a["heat_paid"], 3)
	assert_eq(a["heat_corner"], 2)
	assert_eq(a["heat_boost"], 1)
	assert_eq(a["boosts"], 1)
	assert_eq(a["cooldowns"], 1)
	assert_eq(a["slipstreams"], 1)
	assert_eq(a["max_speed"], 9)
	assert_eq(a["corners_passed"], 2)
	assert_eq(a["corners_clean"], 1)
	assert_eq(a["spaces"], 7)
	assert_eq(b["heat_shift"], 1)
	assert_eq(b["spin_outs"], 1)
	assert_eq(b["stress_taken"], 2)
	assert_eq(b["slipstreams"], 0)
	assert_eq(b["adrenaline"], 1)
	assert_eq(b["blocked"], 1)
	assert_eq(b["spaces"], 0, "spin-out moves do not count")
	assert_eq(b["symbols_used"], 1)
	assert_eq(m.of(9)["heat_paid"], 0, "unknown player: blank")


func test_dict_round_trip_through_json() -> void:
	var m := MatchStats.new(2)
	m.add_event({"type": "heat_paid", "p": 1, "amount": 4, "cause": "corner"})
	var back := MatchStats.new()
	back.load_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	assert_eq(back.player_count(), 2)
	assert_eq(back.all(), m.all())
	assert_typeof(back.of(1)["heat_paid"], TYPE_INT)


func test_every_stat_has_a_french_label() -> void:
	for key: String in MatchStats.KEYS:
		assert_ne(Txt.UI.stat_label(key), "Statistique", key)
		assert_ne(Txt.UI.stat_hint(key), "", key)
