extends GutTest
## Garage module: seeded full races (draft + every symbol path through the
## scripted driver), determinism and snapshot round-trips mid-race.

const F := preload("res://tests/support/core_fixture.gd")
const Driver := preload("res://tests/support/scripted_driver.gd")


func test_full_garage_races_terminate() -> void:
	var seen := {}
	var pools := [[true, false], [false, true], [true, true]]
	for players in range(1, 7):
		for seed_value in [3, 11, 29]:
			for pool: Array in pools:
				var c := F.garage_config(players, pool[0], pool[1], false, seed_value)
				c.laps = 2
				var e := RaceEngine.create(c, F.track(2))
				var res := Driver.run_race(e)
				var label := "%d players seed %d pool %s" % [players, seed_value, pool]
				assert_true(res["finished"], label)
				assert_eq(res["violations"], [], label)
				for ev: Dictionary in res["events"]:
					seen[ev.get("kind", ev["type"])] = true
	for key in ["cost_paid", "cost_fallback", "direct_play", "speed_chosen", "refresh", "draft_done"]:
		assert_true(seen.has(key), "exercised: " + key)
	for kind in SymbolKind.ALL:
		if kind != SymbolKind.HEAT:
			assert_true(seen.has(kind), "symbol exercised: " + kind)


func test_quick_start_race_terminates() -> void:
	for players in [2, 5]:
		var e := RaceEngine.create(F.garage_config(players, true, false, true, 5), F.track())
		var res := Driver.run_race(e)
		assert_true(res["finished"])
		assert_eq(res["violations"], [])


func test_garage_race_is_deterministic() -> void:
	var a := Driver.run_race(RaceEngine.create(F.garage_config(4, true, true, false, 8), F.track()))
	var b := Driver.run_race(RaceEngine.create(F.garage_config(4, true, true, false, 8), F.track()))
	assert_eq(JSON.stringify(a["events"]), JSON.stringify(b["events"]))


func test_snapshot_round_trip_during_garage_race() -> void:
	var e := RaceEngine.create(F.garage_config(3, true, true, false, 17), F.track())
	var checked := 0
	var n := 0
	while e.state.phase != RacePhase.FINISHED and n < 3000:
		var p := e.pending_players()[0]
		var cmd := Driver.decide(e, p)
		if n % 7 == 0:
			var json := JSON.stringify(e.snapshot(RaceEngine.OMNISCIENT))
			var copy := RaceEngine.from_snapshot(JSON.parse_string(json))
			var a := e.submit(p, cmd)
			var b := copy.submit(p, cmd)
			assert_eq(JSON.stringify(a.events), JSON.stringify(b.events), "replay at command %d" % n)
			checked += 1
		else:
			assert_true(e.submit(p, cmd).ok)
		n += 1
	assert_eq(e.state.phase, RacePhase.FINISHED)
	assert_gt(checked, 10)
