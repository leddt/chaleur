extends GutTest
## rules-garage §7 scenarios 27–29 and 34. Accelerate (advanced rules p. 4):
## "+1 Speed for every '+' symbol used this turn (from Upgrades, Stress,
## Boost…); if you do, you must increase it for all of them". Only "+" symbols
## count (upgrade "+", Stress cards, Boost); it is used during React like any
## optional symbol and counts what was used *so far*.

const F := preload("res://tests/support/core_fixture.gd")
const G := preload("res://tests/support/garage_fixture.gd")


func _accelerate(e: RaceEngine, card: String) -> CmdResult:
	return e.submit(0, {
		"type": "use_symbol", "card": card, "symbol": G.symbol_index(e, card, SymbolKind.ACCELERATE),
	})


func test_27_stress_plus_boost() -> void:
	var t := G.turn(["upg_47_4wd", "stress"], ["speed_2", "speed_3", "speed_4"], 20, 0)
	var e: RaceEngine = t["e"]
	var card := G.id_in(e, 0, "play", "upg_47_4wd")
	assert_eq(e.state.turn.speed(), 5)
	assert_true(e.options(0)["garage"]["accelerate"][0]["ok"])
	assert_true(e.submit(0, {"type": "boost"}).ok)
	assert_eq(e.options(0)["garage"]["accelerate_bonus"], 3, "Stress + '+' + Boost")
	var before := e.state.player(0).progress
	var r := _accelerate(e, card)
	assert_true(r.ok)
	assert_eq(G.used(r.events, SymbolKind.ACCELERATE)[0]["bonus"], 3)
	assert_eq(e.state.player(0).progress, before + 3, "moves at once")
	assert_eq(F.of_type(r.events, "move")[0]["cause"], "accelerate")
	assert_eq(F.of_type(r.events, "speed_total")[0]["speed"], 2 + 3 + 4 + 3)
	r = e.submit(0, {"type": "end_react"})
	assert_eq(F.of_type(r.events, "corner")[0]["speed"], 12, "Accelerate counts for the corner check")


func test_27b_only_plus_symbols_count() -> void:
	# 4WD "+" and Tyres ("+", Cooldown, Slipstream, Adjust Speed Limit).
	var t := G.turn(["upg_47_4wd", "upg_40_tyres"], ["speed_1", "speed_1", "speed_1"], 6, 0, ["heat"])
	var e: RaceEngine = t["e"]
	assert_eq(e.options(0)["garage"]["accelerate_bonus"], 2, "two '+'; Adjust Speed Limit does not count")
	assert_true(e.submit(0, {"type": "cooldown"}).ok)
	assert_eq(e.options(0)["garage"]["accelerate_bonus"], 2, "Cooldown does not count")


func test_27c_optional_never_automatic() -> void:
	var t := G.turn(["upg_47_4wd"], ["speed_2", "speed_2"], 6, 0)
	var e: RaceEngine = t["e"]
	var before := e.state.player(0).progress
	var r := e.submit(0, {"type": "end_react"})
	assert_eq(G.used(r.events, SymbolKind.ACCELERATE), [], "not used unless asked")
	assert_eq(e.state.player(0).progress, before)


func test_28_counts_plus_used_so_far_only() -> void:
	var t := G.turn(["upg_47_4wd"], ["speed_2", "speed_3"], 6, 0)
	var e: RaceEngine = t["e"]
	var r := _accelerate(e, G.id_in(e, 0, "play", "upg_47_4wd"))
	assert_eq(G.used(r.events, SymbolKind.ACCELERATE)[0]["bonus"], 1, "only the '+' so far")
	var before := e.state.player(0).progress
	assert_true(e.submit(0, {"type": "boost"}).ok, "Boost still possible afterwards")
	assert_eq(e.state.player(0).progress, before + 3, "the later Boost adds its card only")
	assert_false(_accelerate(e, G.id_in(e, 0, "play", "upg_47_4wd")).ok, "once per icon")


func test_29_two_accelerate_icons() -> void:
	var deck := ["speed_1", "speed_1", "speed_1", "speed_1", "speed_1", "speed_1", "speed_1"]
	var t := G.turn(["upg_47_4wd"], deck, 6, 0, ["upg_28_gas_pedal"])
	var e: RaceEngine = t["e"]
	var dp := G.id_in(e, 0, "hand", "upg_28_gas_pedal")
	assert_true(e.submit(0, {"type": "direct_play", "card": dp}).ok)
	assert_eq(e.options(0)["garage"]["accelerate_bonus"], 1, "only the 4WD '+' (Direct Play / Scrap are not '+')")
	assert_eq(e.options(0)["garage"]["accelerate"].size(), 2)
	var before := e.state.player(0).progress
	assert_true(_accelerate(e, G.id_in(e, 0, "play", "upg_47_4wd")).ok)
	assert_true(_accelerate(e, dp).ok)
	assert_eq(e.state.player(0).progress, before + 2, "each icon adds +1 per '+'; Accelerate is not a '+'")


func test_accelerate_needs_a_plus_used() -> void:
	var t := G.turn(["upg_28_gas_pedal"], ["speed_1"] , 6, 0)
	var e: RaceEngine = t["e"]
	var acc: Dictionary = e.options(0)["garage"]["accelerate"][0]
	assert_eq([acc["ok"], acc.get("reason")], [false, "no_plus_used"])


func test_34_spin_out_after_accelerate() -> void:
	var control := G.turn(["upg_47_4wd", "speed_4"], ["speed_4", "speed_1"], 4, 0)
	var ev := F.finish_turn(control["e"], 0)
	assert_eq(F.of_type(ev, "spin_out"), [], "speed 8 at limit 4 with 4 Heat")
	var t := G.turn(["upg_47_4wd", "speed_4"], ["speed_4", "speed_1"], 4, 0)
	var e: RaceEngine = t["e"]
	ev = _accelerate(e, G.id_in(e, 0, "play", "upg_47_4wd")).events
	ev.append_array(F.finish_turn(e, 0))
	var corner := F.of_type(ev, "corner")[0]
	assert_eq([corner["speed"], corner["excess"], corner["ok"]], [9, 5, false])
	var spin := F.of_type(ev, "spin_out")[0]
	assert_eq(spin["stress"], 1, "gear 2: 1 Stress")


func test_d13_failed_stress_flip_not_counted() -> void:
	var t := G.turn(["upg_47_4wd", "stress"], [], 6, 0)
	assert_eq(t["e"].options(0)["garage"]["accelerate_bonus"], 0, "nothing flipped, nothing counted")


func test_symbol_events_and_options_shape() -> void:
	var t := G.turn(["upg_23_fuel"], ["speed_2", "speed_1"], 6, 0, ["heat"])
	var e: RaceEngine = t["e"]
	var plus := G.used(t["events"], SymbolKind.PLUS)[0]
	for key in ["p", "card", "symbol", "kind", "amount"]:
		assert_true(plus.has(key), key)
	var g: Dictionary = e.options(0)["garage"]
	for key in ["draft", "symbols", "accelerate", "accelerate_bonus", "costs", "choices", "direct_play"]:
		assert_true(g.has(key), key)
	var by_kind := {}
	for s: Dictionary in g["symbols"]:
		by_kind[s["kind"]] = s
	assert_eq(by_kind[SymbolKind.PLUS]["reason"], "symbol_used")
	assert_eq(by_kind[SymbolKind.SALVAGE]["reason"], "discard_empty")
	assert_eq(by_kind[SymbolKind.COOLDOWN]["reason"], "symbol_unavailable")
	assert_eq(F.engine(1).options(0)["garage"], null)
	assert_false(e.options(1).has("turn"))
