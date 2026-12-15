extends GutTest
## rules-core §5 scenario 57 (seeded full races with scripted drivers, 1–6
## players) + determinism and conservation invariants.

const F := preload("res://tests/support/core_fixture.gd")
const Driver := preload("res://tests/support/scripted_driver.gd")


func test_57_full_races_terminate() -> void:
	for players in range(1, 7):
		for seed_value in [1, 7, 13, 21, 34]:
			var e := F.engine(players, 2, seed_value)
			var res := Driver.run_race(e)
			assert_true(res["finished"], "%d players seed %d finished" % [players, seed_value])
			assert_eq(res["violations"], [], "%d players seed %d invariants" % [players, seed_value])
			var ranks := []
			for p in e.state.players:
				ranks.append(p.rank)
			ranks.sort()
			assert_eq(ranks, range(1, players + 1))


func test_same_seed_same_events() -> void:
	var a := Driver.run_race(F.engine(4, 1, 99))
	var b := Driver.run_race(F.engine(4, 1, 99))
	assert_eq(a["events"].size(), b["events"].size())
	assert_eq(JSON.stringify(a["events"]), JSON.stringify(b["events"]))
	var c := Driver.run_race(F.engine(4, 1, 100))
	assert_ne(JSON.stringify(a["events"]), JSON.stringify(c["events"]), "different seed, different race")
