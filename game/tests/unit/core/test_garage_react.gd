extends GutTest
## rules-garage §7 scenarios 19–26 and 30–33 (React symbols, Direct Play,
## Extra Heat, multi-speed, cluttered) and regressions D2, D3, D12.

const F := preload("res://tests/support/core_fixture.gd")
const G := preload("res://tests/support/garage_fixture.gd")


func _use(e: RaceEngine, card: String, kind: String, args: Dictionary) -> CmdResult:
	return e.submit(0, {"type": "use_symbol", "card": card, "symbol": G.symbol_index(e, card, kind), "args": args})


func test_19_cooldown_stacking() -> void:
	var heat := ["heat", "heat", "heat", "heat", "heat", "heat", "heat", "heat"]
	var t := G.turn(["upg_03_4wd"], ["speed_1", "speed_2"], 0, 10, heat)
	var e: RaceEngine = t["e"]
	assert_eq(e.state.step, RaceStep.REACT)
	assert_eq(e.options(0)["actions"]["cooldown"]["max"], 7, "gear 1 (3) + Adrenaline (1) + symbol (3)")
	var n := 0
	while e.submit(0, {"type": "cooldown"}).ok:
		n += 1
	assert_eq(n, 7)
	assert_eq(e.state.player(0).hand.size(), 1)
	assert_eq(G.used(e.state.take_events(), SymbolKind.COOLDOWN), [], "events were already returned")
	var symbol: Dictionary = e.options(0)["garage"]["symbols"].filter(
		func(s: Dictionary) -> bool: return s["kind"] == SymbolKind.COOLDOWN)[0]
	assert_eq(symbol["state"], "used")
	assert_eq(symbol["reason"], "symbol_used")


func test_19b_cooldown_capped_by_hand() -> void:
	var t := G.turn(["upg_03_4wd"], ["speed_1", "speed_2"], 0, 10, ["heat", "heat"])
	var e: RaceEngine = t["e"]
	var r := e.submit(0, {"type": "cooldown"})
	assert_eq(G.used(r.events, SymbolKind.COOLDOWN).size(), 1, "first cooldown uses the symbol")
	assert_true(e.submit(0, {"type": "cooldown"}).ok)
	assert_eq(e.check(0, {"type": "cooldown"}).reason, &"no_heat_in_hand")


func test_20_reduce_stress() -> void:
	var t := G.turn(["upg_04_bodywork"], [], 6, 10, ["stress", "stress", "stress", "speed_1"])
	var e: RaceEngine = t["e"]
	var card := G.id_in(e, 0, "play", "upg_04_bodywork")
	var stress := e.state.player(0).hand.slice(0, 3)
	var plain := G.id_in(e, 0, "hand", "speed_1")
	assert_eq(_check(e, card, SymbolKind.REDUCE_STRESS, {"cards": stress}).reason, &"too_many_cards")
	assert_eq(_check(e, card, SymbolKind.REDUCE_STRESS, {"cards": [plain]}).reason, &"not_stress_card")
	var r := _use(e, card, SymbolKind.REDUCE_STRESS, {"cards": stress.slice(0, 2)})
	assert_true(r.ok)
	assert_eq(F.def_ids(e, e.state.player(0).hand).count("stress"), 1)
	assert_eq(e.state.player(0).discard, stress.slice(0, 2))
	assert_eq(G.used(r.events, SymbolKind.REDUCE_STRESS)[0]["cards"].size(), 2)
	assert_eq(_check(e, card, SymbolKind.REDUCE_STRESS, {"cards": []}).reason, &"symbol_used")


func test_20b_reduce_stress_without_stress() -> void:
	var t := G.turn(["upg_05_bodywork"], [], 6, 10, ["speed_1"])
	var e: RaceEngine = t["e"]
	var card := G.id_in(e, 0, "play", "upg_05_bodywork")
	assert_eq(_check(e, card, SymbolKind.REDUCE_STRESS, {"cards": []}).reason, &"no_stress_in_hand")


func test_21_salvage() -> void:
	var t := G.turn(["upg_22_fuel"], ["speed_4"], 6)
	var e: RaceEngine = t["e"]
	var discard := F.set_pile(e, 0, "discard", ["speed_1", "speed_2", "speed_3"])
	var card := G.id_in(e, 0, "play", "upg_22_fuel")
	assert_eq(_check(e, card, SymbolKind.SALVAGE, {"cards": discard}).reason, &"too_many_cards")
	assert_eq(_check(e, card, SymbolKind.SALVAGE, {"cards": ["x"]}).reason, &"not_in_discard")
	assert_true(_check(e, card, SymbolKind.SALVAGE, {"cards": []}).ok, "0 cards allowed")
	assert_true(_use(e, card, SymbolKind.SALVAGE, {"cards": discard.slice(0, 2)}).ok)
	var ps := e.state.player(0)
	assert_eq(ps.discard, discard.slice(2))
	assert_eq(ps.deck.size(), 3)
	for id in discard.slice(0, 2):
		assert_true(id in ps.deck)


func test_22_slipstream_boost_auto() -> void:
	var t := G.turn(["upg_15_rpm"], [], 6, 0, [], 3)
	var e: RaceEngine = t["e"]
	assert_eq(e.state.player(0).progress, 2)
	assert_eq(e.options(0)["actions"]["slipstream"]["distance"], 4, "no React activation needed")
	e.submit(0, {"type": "end_react"})
	assert_eq(e.state.step, RaceStep.SLIPSTREAM)
	var r := e.submit(0, {"type": "slipstream", "use": true, "boost": 2})
	assert_eq(e.state.player(0).progress, 6)
	assert_eq(G.used(r.events, SymbolKind.SLIPSTREAM).size(), 1)
	var no := G.turn(["upg_15_rpm"], [], 6, 0, [], 3)
	no["e"].submit(0, {"type": "end_react"})
	r = no["e"].submit(0, {"type": "slipstream", "use": false})
	assert_eq(no["e"].state.player(0).progress, 2)
	assert_eq(G.used(r.events, SymbolKind.SLIPSTREAM), [])


func test_23_refresh() -> void:
	var deck := ["speed_1", "speed_1", "speed_1", "speed_1", "speed_1", "speed_1", "speed_1", "speed_1"]
	var t := G.turn(["upg_34_suspension"], deck)
	var e: RaceEngine = t["e"]
	var card := G.id_in(e, 0, "play", "upg_34_suspension")
	var refresh: Dictionary = e.options(0)["garage"]["symbols"][0]
	assert_eq([refresh["kind"], refresh["on"], refresh["ok"]], [SymbolKind.REFRESH, false, true], "optional: off until chosen")
	assert_true(_use(e, card, SymbolKind.REFRESH, {"on": true}).ok)
	var ev := F.finish_turn(e, 0)
	assert_eq(G.used(ev, SymbolKind.REFRESH).size(), 1)
	assert_eq(F.of_type(ev, "refresh")[0]["cards"][0]["id"], card)
	assert_true(card in e.state.player(0).hand, "back on top, then drawn")
	assert_false(card in e.state.player(0).discard)
	var off := G.turn(["upg_34_suspension"], deck)
	var off_e: RaceEngine = off["e"]
	var off_card := G.id_in(off_e, 0, "play", "upg_34_suspension")
	ev = F.finish_turn(off_e, 0)
	assert_eq(G.used(ev, SymbolKind.REFRESH), [], "never applied unless the player chose it")
	assert_true(off_card in off_e.state.player(0).discard)


func test_24_direct_play() -> void:
	var t := G.turn(["speed_1"], ["speed_3", "speed_2"], 6, 4, ["upg_24_gas_pedal"])
	var e: RaceEngine = t["e"]
	var card := G.id_in(e, 0, "hand", "upg_24_gas_pedal")
	var dp: Array = e.options(0)["garage"]["direct_play"]
	assert_eq(dp.size(), 1)
	assert_true(dp[0]["ok"])
	var r := e.submit(0, {"type": "direct_play", "card": card})
	assert_true(r.ok)
	assert_eq(F.types(r.events)[0], "direct_play")
	assert_eq(e.state.player(0).progress, 6)
	var move := F.of_type(r.events, "move")[0]
	assert_eq(move["cause"], "direct_play")
	assert_eq(G.used(r.events, SymbolKind.SCRAP)[0]["cards"][0]["def"], "speed_3")
	assert_eq(G.used(r.events, SymbolKind.DIRECT_PLAY).size(), 1)
	assert_true(card in e.state.player(0).play)
	var corner := F.of_type(F.finish_turn(e, 0), "corner")[0]
	assert_eq(corner["speed"], 2, "speed_1 + Direct Play 1 counts for the corner")


func test_25_d2_direct_play_unpaid_falls_back() -> void:
	var t := G.turn(["speed_1"], ["speed_2", "speed_4"], 0, 10, ["upg_27_gas_pedal"])
	var e: RaceEngine = t["e"]
	var card := G.id_in(e, 0, "hand", "upg_27_gas_pedal")
	var dp: Dictionary = e.options(0)["garage"]["direct_play"][0]
	assert_eq([dp["cost"], dp["cost_payable"]], [1, false])
	var r := e.submit(0, {"type": "direct_play", "card": card})
	assert_true(r.ok)
	assert_eq(e.state.player(0).progress, 13, "moved by the fallback card (2), not +4")
	assert_true(card in e.state.player(0).discard)
	assert_eq(F.of_type(r.events, "cost_fallback")[0]["replacement"]["def"], "speed_2")
	assert_eq(e.state.turn.speed(), 3)
	assert_eq(e.options(0)["actions"]["cooldown"]["max"], 4, "no Cooldown symbol from the fallen card")
	assert_eq(G.used(r.events, SymbolKind.DIRECT_PLAY), [])


func test_25b_direct_play_pays_before_moving() -> void:
	var t := G.turn(["speed_1"], [], 1, 10, ["upg_27_gas_pedal"])
	var e: RaceEngine = t["e"]
	var r := e.submit(0, {"type": "direct_play", "card": G.id_in(e, 0, "hand", "upg_27_gas_pedal")})
	var types := F.types(r.events)
	assert_lt(types.find("cost_paid"), types.find("move"))
	assert_eq(e.state.player(0).progress, 15)
	assert_eq(e.state.player(0).engine.size(), 0)
	assert_eq(e.options(0)["actions"]["cooldown"]["max"], 5, "its Cooldown symbol joins the quota")


func test_26_d3_direct_play_card_in_plan() -> void:
	var t := G.turn(["upg_25_gas_pedal"], ["speed_1", "speed_2", "speed_3"])
	var e: RaceEngine = t["e"]
	assert_eq(e.state.turn.speed(), 2)
	assert_eq(G.used(t["events"], SymbolKind.SCRAP)[0]["cards"].size(), 2)
	var hand := F.staged()
	F.set_pile(hand, 0, "hand", ["upg_24_gas_pedal", "upg_25_gas_pedal", "upg_26_gas_pedal", "upg_28_gas_pedal", "heat"])
	hand.state.player(0).gear = 3
	var gears: Array = hand.options(0)["plan"]["gears"]
	assert_false(gears[3]["cluttered"], "Gas Pedals are playable in step 2")


func test_30_extra_heat_card() -> void:
	var e := F.staged()
	F.set_pile(e, 0, "hand", ["upg_17_heat", "speed_1"])
	var extra := G.id_in(e, 0, "hand", "upg_17_heat")
	assert_eq(e.check(0, {"type": "plan", "gear": 1, "cards": [extra]}).reason, &"heat_not_playable")
	var t := G.turn(["upg_07_brakes"], [], 0, 10, ["upg_17_heat"])
	var g: RaceEngine = t["e"]
	var extra_id := G.id_in(g, 0, "hand", "upg_17_heat")
	assert_true(g.submit(0, {"type": "cooldown", "card": extra_id}).ok)
	assert_eq(g.state.player(0).engine, [extra_id])
	var brakes := G.id_in(g, 0, "play", "upg_07_brakes")
	assert_true(g.submit(0, {"type": "pay_cost", "card": brakes, "symbol": 0}).ok)
	assert_true(extra_id in g.state.player(0).discard)
	var d := G.turn(["speed_1"], [], 6, 10, ["upg_48_heat", "speed_2"])
	F.advance_to(d["e"], 0, RaceStep.DISCARD)
	var heat_id := G.id_in(d["e"], 0, "hand", "upg_48_heat")
	assert_eq(d["e"].check(0, {"type": "discard", "cards": [heat_id]}).reason, &"not_discardable")


func test_31_heat_upgrade_skipped_by_flip() -> void:
	var t := G.turn(["upg_01_4wd"], ["upg_48_heat", "speed_2"])
	var flip := F.of_type(t["events"], "flip")[0]
	assert_eq(flip["discarded"][0]["def"], "upg_48_heat")
	assert_eq(flip["result"]["def"], "speed_2")


func test_32_multi_speed_requires_choice() -> void:
	var t := G.turn(["upg_31_rpm"])
	var e: RaceEngine = t["e"]
	assert_eq(e.state.sub_step, RaceStep.REVEAL_CHOICE)
	assert_eq(e.check(0, {"type": "end_react"}).reason, &"wrong_step")
	var card := G.id_in(e, 0, "play", "upg_31_rpm")
	var r := e.check(0, {"type": "choose_speed", "card": card, "speed": 3})
	assert_eq(r.reason, &"invalid_speed")
	assert_eq(r.reason_args["speeds"], [1, 2])
	assert_true(e.submit(0, {"type": "choose_speed", "card": card, "speed": 2}).ok)
	assert_eq(e.state.step, RaceStep.REACT)
	assert_eq(e.state.player(0).progress, 12)
	assert_eq(e.check(0, {"type": "choose_speed", "card": card, "speed": 1}).reason, &"wrong_step")


func test_33_cluttered_ignores_upgrades() -> void:
	var e := RaceEngine.create(F.garage_config(1, true, false, true), F.track())
	F.place(e, 0, 10)
	F.restart_round(e)
	F.set_pile(e, 0, "hand", ["upg_44_wing", "heat", "heat", "heat", "heat", "heat", "heat"])
	F.set_heat(e, 0, 3)
	e.state.player(0).gear = 2
	var ev := F.plan(e, 0, 2, ["upg_44_wing", "heat"]).events
	ev.append_array(F.finish_turn(e, 0))
	assert_eq(F.of_type(ev, "cluttered").size(), 1)
	assert_eq(F.of_type(ev, "symbol_used"), [])
	assert_eq(F.of_type(ev, "cost_paid"), [])
	assert_eq(e.state.player(0).progress, 10)
	assert_eq(e.state.player(0).engine.size(), 3)
	assert_true(G.id_in(e, 0, "discard", "upg_44_wing") != "" or G.id_in(e, 0, "deck", "upg_44_wing") != "")


func _check(e: RaceEngine, card: String, kind: String, args: Dictionary) -> CmdResult:
	return e.check(0, {"type": "use_symbol", "card": card, "symbol": G.symbol_index(e, card, kind), "args": args})
