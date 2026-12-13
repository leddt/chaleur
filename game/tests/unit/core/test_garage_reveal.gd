extends GutTest
## rules-garage §7 scenarios 9–18 (reveal: "+" flips, Heat costs, fallback,
## Scrap, Adjust Speed Limit) and regressions D1, D7.

const F := preload("res://tests/support/core_fixture.gd")
const G := preload("res://tests/support/garage_fixture.gd")


func test_09_plus_flip() -> void:
	var t := G.turn(["upg_01_4wd"], ["heat", "stress", "speed_3", "speed_1"])
	var e: RaceEngine = t["e"]
	var flip := F.of_type(t["events"], "flip")[0]
	assert_eq(flip["cause"], "plus")
	assert_eq(F.def_ids(e, flip["discarded"].map(func(c: Dictionary) -> String: return c["id"])), ["heat", "stress"])
	assert_eq(flip["result"]["def"], "speed_3")
	assert_true(flip["result"]["id"] in e.state.player(0).play)
	assert_eq(e.state.turn.speed(), 7)
	assert_eq(e.state.turn.symbols_used.size(), 1)
	assert_eq(e.options(0)["turn"]["symbols_used"], 1)
	var used := G.used(t["events"], SymbolKind.PLUS)[0]
	assert_eq(used["results"].size(), 1)


func test_10_plus_three_skips_upgrades() -> void:
	var t := G.turn(["upg_02_4wd"], ["speed_1", "upg_04_bodywork", "speed_2", "speed_4"])
	var e: RaceEngine = t["e"]
	var flips := F.of_type(t["events"], "flip")
	assert_eq(flips.size(), 3)
	assert_eq(flips[1]["discarded"][0]["def"], "upg_04_bodywork")
	assert_eq(e.state.turn.speed(), 7)
	assert_eq(e.state.turn.symbols_used.size(), 3, "one per resolved +")


func test_11_cost_must_be_paid_then_choice() -> void:
	var t := G.turn(["upg_07_brakes"], [], 1)
	var e: RaceEngine = t["e"]
	assert_eq(e.state.sub_step, RaceStep.REVEAL_COSTS)
	assert_true(["REVEAL_COSTS", "active", ""] in F.steps(t["events"], 0))
	var card := G.id_in(e, 0, "play", "upg_07_brakes")
	assert_eq(e.check(0, {"type": "end_react"}).reason, &"wrong_step")
	assert_eq(e.check(0, {"type": "choose_speed", "card": card, "speed": 3}).reason, &"wrong_step")
	var costs: Array = e.options(0)["garage"]["costs"]
	assert_eq(costs.size(), 1)
	assert_true(costs[0]["ok"])
	assert_eq(e.options(0)["mandatory_left"].size(), 1)
	var r := e.submit(0, {"type": "pay_cost", "card": card, "symbol": 0})
	assert_true(r.ok)
	assert_eq(F.types(r.events).slice(0, 2), ["heat_paid", "cost_paid"])
	assert_eq(F.of_type(r.events, "heat_paid")[0]["cause"], "upgrade")
	assert_eq(e.state.sub_step, RaceStep.REVEAL_CHOICE)
	assert_eq(e.options(0)["garage"]["choices"], [{"card": card, "speeds": [1, 2, 3, 4]}])
	r = e.submit(0, {"type": "choose_speed", "card": card, "speed": 3})
	assert_true(r.ok)
	assert_eq(F.of_type(r.events, "speed_chosen")[0]["speed"], 3)
	assert_eq(e.state.turn.speed(), 3)
	assert_eq(e.state.player(0).progress, 13)
	assert_eq(e.state.player(0).engine.size(), 0)
	assert_eq(e.state.turn.symbols_used.size(), 1, "the paid Heat icon counts")


func test_12_cooldown_while_settling() -> void:
	var t := G.turn(["upg_07_brakes"], [], 0, 10, ["heat"])
	var e: RaceEngine = t["e"]
	assert_eq(e.state.sub_step, RaceStep.REVEAL_COSTS)
	var card := G.id_in(e, 0, "play", "upg_07_brakes")
	var cost: Dictionary = e.options(0)["garage"]["costs"][0]
	assert_eq(cost["reason"], "need_heat")
	assert_true(cost["affordable"])
	assert_true(e.options(0)["actions"]["cooldown"]["ok"])
	assert_true(e.submit(0, {"type": "cooldown"}).ok)
	assert_true(e.submit(0, {"type": "pay_cost", "card": card, "symbol": 0}).ok)
	assert_eq(e.state.sub_step, RaceStep.REVEAL_CHOICE)


func test_13_unpayable_cost_falls_back() -> void:
	var t := G.turn(["upg_07_brakes"], ["stress", "speed_2"], 0)
	var e: RaceEngine = t["e"]
	var ev: Array[Dictionary] = t["events"]
	assert_eq(e.state.sub_step, "", "no cost, no choice to wait for")
	var card := G.id_in(e, 0, "discard", "upg_07_brakes")
	assert_ne(card, "", "upgrade discarded")
	var flip := F.of_type(ev, "flip")[0]
	assert_eq([flip["cause"], flip["source"]], ["fallback", card])
	var fb := F.of_type(ev, "cost_fallback")[0]
	assert_eq(fb["card"], card)
	assert_eq(fb["replacement"]["def"], "speed_2")
	assert_lt(F.types(ev).find("flip"), F.types(ev).find("cost_fallback"))
	assert_eq(e.state.turn.speed(), 2)
	assert_eq(e.state.turn.symbols_used.size(), 0, "D14: fallback flip not counted")
	assert_eq(F.of_type(ev, "speed_chosen").size(), 0)


func test_14_d1_unpaid_wing_uses_printed_limit() -> void:
	var t := G.turn(["upg_46_wing"], ["speed_4"], 0, 2)
	var e: RaceEngine = t["e"]
	assert_eq(e.state.turn.limit_adjust, 0)
	var ev := F.finish_turn(e, 0)
	var corner := F.of_type(ev, "corner")[0]
	assert_eq(corner["limit"], 4, "printed limit, no +3")
	assert_eq(corner["speed"], 4)
	assert_true(corner["ok"])
	assert_eq(G.used(t["events"] + ev, SymbolKind.ADJUST_LIMIT), [])


func test_15_d1_unpaid_turbo_does_not_scrap() -> void:
	var deck := ["speed_2", "speed_1", "speed_1", "speed_1", "speed_1", "speed_1", "speed_1"]
	var t := G.turn(["upg_43_turbo"], deck, 0)
	var e: RaceEngine = t["e"]
	assert_eq(e.state.player(0).deck.size(), 6, "only the fallback flip took a card")
	assert_eq(F.def_ids(e, e.state.player(0).discard), ["upg_43_turbo"])
	assert_eq(G.used(t["events"], SymbolKind.SCRAP), [])


func test_paid_turbo_scraps_after_paying() -> void:
	var deck := ["speed_1", "speed_1", "speed_1", "speed_1", "speed_1", "speed_1", "speed_4"]
	var t := G.turn(["upg_43_turbo"], deck, 1)
	var e: RaceEngine = t["e"]
	var card := G.id_in(e, 0, "play", "upg_43_turbo")
	var r := e.submit(0, {"type": "pay_cost", "card": card, "symbol": 0})
	var scrap := G.used(r.events, SymbolKind.SCRAP)[0]
	assert_eq(scrap["cards"].size(), 6)
	assert_eq(F.def_ids(e, e.state.player(0).deck), ["speed_4"])
	assert_eq(e.state.turn.speed(), 8)


func test_16_d7_plus_before_scrap() -> void:
	var t := G.turn(["upg_21_cooling", "upg_03_4wd"], ["speed_4", "speed_1", "speed_2", "speed_3"])
	var e: RaceEngine = t["e"]
	var ev: Array[Dictionary] = t["events"]
	assert_eq(F.of_type(ev, "flip")[0]["result"]["def"], "speed_4")
	var scrap := G.used(ev, SymbolKind.SCRAP)[0]
	assert_eq(scrap["cards"].map(func(c: Dictionary) -> String: return c["def"]), ["speed_1", "speed_2"])
	assert_lt(ev.find(F.of_type(ev, "flip")[0]), ev.find(scrap))
	assert_eq(e.state.turn.speed(), 8)


func test_17_positive_limit_adjust() -> void:
	var t := G.turn(["upg_37_tyres", "speed_3"], ["speed_1", "speed_1"], 0, 14)
	var e: RaceEngine = t["e"]
	assert_eq(e.state.turn.limit_adjust, 1)
	assert_eq(e.options(0)["turn"]["limit_adjust"], 1)
	var ev := F.finish_turn(e, 0)
	var corner := F.of_type(ev, "corner")[0]
	assert_eq([corner["limit"], corner["speed"], corner["heat_paid"]], [4, 4, 0])


func test_18_negative_limit_adjust_all_corners() -> void:
	var t := G.turn(["upg_36_tyres", "speed_1"], [], 2, 15)
	var ev := F.finish_turn(t["e"], 0)
	var corner := F.of_type(ev, "corner")[0]
	assert_eq([corner["limit"], corner["speed"], corner["heat_paid"]], [2, 3, 1])
	var two := G.turn(["upg_36_tyres", "speed_4", "speed_4"], [], 20, 4)
	var corners := F.of_type(F.finish_turn(two["e"], 0), "corner")
	assert_eq(corners.map(func(c: Dictionary) -> int: return c["limit"]), [3, 4])
	assert_eq(corners.map(func(c: Dictionary) -> int: return c["excess"]), [7, 6])
