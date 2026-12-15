extends GutTest
## All-bot races (BotDriver) on both real track shapes, 1–6 players, 1–3 laps,
## Garage off / Regular / Advanced / quick start, with invariants checked
## after every command (tests/support/bot_race.gd). Logs rounds per race and
## spin-outs per level.

const Sim := preload("res://tests/support/bot_race.gd")

const GARAGE_MODES: Array[String] = ["off", "regular", "advanced", "quick"]
const SHAPES: Array = [Sim.LIMOILOU, Sim.ORSAINVILLE]
const LEVEL_NAMES: Array[String] = ["Prudent", "Équilibré", "Agressif"]
## Seeds per track and seat rotation in the level benchmark.
const BENCHMARK_SEEDS := 4

var _rounds := 0
var _races := 0
var _spins: Array[int] = [0, 0, 0]
var _cars: Array[int] = [0, 0, 0]


func test_bot_races_hold_every_invariant() -> void:
	for players in range(1, 7):
		for laps in range(1, 4):
			for mode in GARAGE_MODES.size():
				for shape in SHAPES.size():
					_race(players, laps, mode, shape)
	gut.p("%d races, %.1f rounds per race on average" % [_races, float(_rounds) / _races])
	for level in LEVEL_NAMES.size():
		gut.p("%s: %d spin-outs over %d cars" % [LEVEL_NAMES[level], _spins[level], _cars[level]])


func test_aggressive_beats_prudent() -> void:
	var ahead := 0
	var races := 0
	for seed_value in BENCHMARK_SEEDS:
		for shape: Array in SHAPES:
			for rotation in 3:
				var levels: Array[int] = []
				for seat in 3:
					levels.append((seat + rotation) % 3)
				var e := RaceEngine.create(Sim.config(3, 2, 2000 + seed_value), Sim.track(shape, 2))
				assert_true(Sim.run(e, levels)["finished"])
				races += 1
				var prudent := e.state.player(levels.find(BotDriver.PRUDENT)).rank
				if e.state.player(levels.find(BotDriver.AGGRESSIVE)).rank < prudent:
					ahead += 1
	gut.p("Agressif finishes ahead of Prudent in %d of %d races" % [ahead, races])
	assert_gt(ahead * 2, races, "level 2 beats level 0 more often than not")


## One race of the matrix; seats get levels 0, 1, 2 in turn.
func _race(players: int, laps: int, mode: int, shape: int) -> void:
	var seed_value := players * 1000 + laps * 100 + mode * 10 + shape
	var levels: Array[int] = []
	for p in players:
		levels.append((p + seed_value) % 3)
	var config := Sim.config(players, laps, seed_value, GARAGE_MODES[mode])
	var e := RaceEngine.create(config, Sim.track(SHAPES[shape], laps))
	var res := Sim.run(e, levels)
	var label := "%d players, %d laps, garage %s, seed %d" % [players, laps, GARAGE_MODES[mode], seed_value]
	assert_true(res["finished"], "finished: " + label)
	assert_eq(res["violations"], [], label)
	_races += 1
	_rounds += int(res["rounds"])
	for p in players:
		_spins[levels[p]] += int(res["spin_outs"][p])
		_cars[levels[p]] += 1
