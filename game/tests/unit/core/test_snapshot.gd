extends GutTest
## Redaction (no hidden information for other viewers), omniscient snapshot
## round-trip (incl. JSON), resuming a race from a snapshot.

const F := preload("res://tests/support/core_fixture.gd")
const Driver := preload("res://tests/support/scripted_driver.gd")


func _quoted(ids: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for id in ids:
		out.append("\"%s\"" % id)
	return out


func _leaks(text: String, ids: Array[String]) -> Array[String]:
	return _quoted(ids).filter(func(q: String) -> bool: return text.contains(q))


func test_viewer_snapshot_hides_secrets() -> void:
	var e := F.engine(3)
	var p0 := e.state.player(0)
	F.plan(e, 0, 1, [e.state.def_id_of(p0.hand[0])])
	var other := JSON.stringify(e.snapshot(1))
	assert_eq(_leaks(other, p0.hand), [], "hand hidden")
	assert_eq(_leaks(other, p0.deck), [], "deck hidden")
	assert_false(other.contains("rng"), "no RNG state")
	assert_false(other.contains("secret"))
	var mine := e.snapshot(0)
	assert_eq(_leaks(JSON.stringify(mine), p0.deck), [], "own deck order hidden too")
	assert_eq((mine["me"]["hand"] as Array).size(), 7)
	assert_eq(mine["me"]["plan"]["gear"], 1)
	var pub: Dictionary = e.snapshot(1)["players"][0]
	assert_true(pub["planned"])
	assert_eq(pub["hand_count"], 7)
	assert_eq(pub["gear"], 1)
	assert_false(e.snapshot(1).has("me") and e.snapshot(1)["me"]["id"] == 0)


func test_play_area_hidden_until_revealed() -> void:
	var e := F.staged([[10, 0], [0, 0]])
	F.plan_cards(e, 0, ["speed_2"])
	F.plan_cards(e, 1, ["speed_4"])
	var snap := e.snapshot(0)
	assert_eq(snap["players"][1]["play"], [], "car 1 not revealed yet")
	assert_eq(snap["players"][1]["play_count"], 1)
	assert_eq(snap["players"][0]["play"].size(), 1, "car 0 revealed")


func test_event_redaction() -> void:
	var e := F.engine(2)
	var evs := e.setup_events()
	var for1 := RaceEngine.redact(evs, 1)
	for ev in F.of_type(for1, "draw"):
		if ev["p"] == 0:
			assert_false(ev.has("cards"), "other's draw stripped")
			assert_eq(ev["count"], 7)
		else:
			assert_eq((ev["cards"] as Array).size(), 7, "own draw kept")
	var omni := RaceEngine.redact(evs, RaceEngine.OMNISCIENT)
	for ev in F.of_type(omni, "draw"):
		assert_true(ev.has("cards"))
	var r := F.plan(e, 0, 1, [e.state.def_id_of(e.state.player(0).hand[0])])
	assert_eq(r.events, [{"type": "plan_submitted", "p": 0}], "plan content stays secret")


func test_public_events_carry_no_private_cards() -> void:
	var res := Driver.run_race(F.engine(3, 1, 5))
	for viewer in 3:
		for ev in RaceEngine.redact(res["events"], viewer):
			if ev.has("private_to") and ev["private_to"] != viewer:
				assert_false(ev.has("cards"), "%s leaked to %d" % [ev["type"], viewer])


func test_omniscient_round_trip_json() -> void:
	var e := F.engine(3, 2, 11)
	for _i in 9:
		var p := e.pending_players()[0]
		e.submit(p, Driver.decide(e, p))
	assert_eq(e.state.phase, RacePhase.RESOLVE)
	var snap := e.snapshot(RaceEngine.OMNISCIENT)
	var text := JSON.stringify(snap)
	var loaded := RaceEngine.from_snapshot(JSON.parse_string(text))
	assert_not_null(loaded)
	assert_eq(JSON.stringify(loaded.snapshot(RaceEngine.OMNISCIENT)), text)
	var a := Driver.run_race(e)
	var b := Driver.run_race(loaded)
	assert_true(a["finished"])
	var skip := e.setup_events().size()
	assert_eq(JSON.stringify(a["events"].slice(skip)), JSON.stringify(b["events"]),
		"resumed race replays identically")


func test_redacted_snapshot_cannot_be_loaded() -> void:
	var e := F.engine(2)
	assert_null(RaceEngine.from_snapshot(e.snapshot(0)))
