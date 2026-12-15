extends GutTest
## Adversarial rules review of the Garage module (advanced rules p. 2–4,
## rules-garage.md, DESIGN §2.4 / §2.11–12). Every test asserts the
## rule-correct behaviour of a confirmed discrepancy.

const F := preload("res://tests/support/core_fixture.gd")
const G := preload("res://tests/support/garage_fixture.gd")


## DESIGN §2.4: Slipstream is refused only if "+2 would cross" the finish line,
## and the Slipstream boost is an optional symbol ("your typical 2 Spaces *may*
## be increased by #", advanced rules p. 4). A plain 2-space slipstream that
## stays before the line must remain possible when the boost would cross it.
func test_slipstream_boost_does_not_forbid_plain_slipstream_near_finish() -> void:
	# Car 0 at 18 plays R.P.M. upg_15 (Speed 2, Slipstream +2) -> 20; car 1 at 21.
	# +2 -> 22 (before the finish at 24), +4 -> 24 (crosses).
	var t := G.turn(["upg_15_rpm"], [], 6, 18, [], 21)
	var e: RaceEngine = t["e"]
	assert_eq(e.state.player(0).progress, 20)
	var ev := e.submit(0, {"type": "end_react"}).events
	var skipped := F.steps(ev, 0).filter(func(s: Array) -> bool: return s[0] == RaceStep.SLIPSTREAM)
	assert_eq(skipped, [[RaceStep.SLIPSTREAM, "active", ""]], "a 2-space slipstream stays legal")
	assert_eq(e.state.step, RaceStep.SLIPSTREAM)
	assert_true(e.submit(0, {"type": "slipstream", "use": true}).ok)
	assert_eq(e.state.player(0).progress, 22, "boost declined: the plain 2 spaces only")



## The Slipstream boost is optional ("may be increased by #"): the player can
## take the plain 2 spaces even when the boost fits before the finish line.
func test_slipstream_boost_can_be_declined() -> void:
	# Car 0 at 8 plays upg_15 (Speed 2, Slipstream +2) -> 10; car 1 at 11.
	var t := G.turn(["upg_15_rpm"], [], 6, 8, [], 11)
	var e: RaceEngine = t["e"]
	e.submit(0, {"type": "end_react"})
	assert_eq(e.state.step, RaceStep.SLIPSTREAM)
	var slip: Dictionary = e.options(0)["actions"]["slipstream"]
	assert_eq(int(slip["base_distance"]), 2)
	assert_eq(int(slip["boost"]), 2)
	assert_eq(int(slip["distance"]), 4)
	assert_eq(int(e.preview_move(0, 0, true, 0)["distance"]), 2)
	assert_eq(int(e.preview_move(0, 0, true, 2)["distance"]), 4)
	var r := e.submit(0, {"type": "slipstream", "use": true, "boost": false})
	assert_true(r.ok)
	assert_eq(e.state.player(0).progress, 12, "boost declined: plain 2 spaces")
	assert_eq(int(F.of_type(r.events, "slipstream")[0]["distance"]), 2)


## The boost is never automatic: a slipstream command without `boost` moves
## the plain 2 spaces and leaves every Slipstream symbol unused.
func test_slipstream_boost_not_taken_by_default() -> void:
	var t := G.turn(["upg_15_rpm"], [], 6, 8, [], 11)
	var e: RaceEngine = t["e"]
	e.submit(0, {"type": "end_react"})
	var r := e.submit(0, {"type": "slipstream", "use": true})
	assert_true(r.ok)
	assert_eq(e.state.player(0).progress, 12, "no boost asked: plain 2 spaces")
	assert_eq(G.used(r.events, SymbolKind.SLIPSTREAM), [], "no Slipstream symbol used")


func test_slipstream_boost_taken_when_asked() -> void:
	for boost: Variant in [2, true]:
		var t := G.turn(["upg_15_rpm"], [], 6, 8, [], 11)
		var e: RaceEngine = t["e"]
		e.submit(0, {"type": "end_react"})
		assert_true(e.submit(0, {"type": "slipstream", "use": true, "boost": boost}).ok)
		assert_eq(e.state.player(0).progress, 14, "boost %s: 2 + 2 spaces" % str(boost))


## Two Slipstream boost cards in play: each symbol is optional on its own, so
## the player can take +0, +1, +2 or +3 extra spaces.
func test_two_slipstream_boosts_are_chosen_independently() -> void:
	# upg_15 (Speed 2, Slipstream +2) + upg_14 (Speed 1, Slipstream +1): 7 -> 10; car 1 at 11.
	var t := G.turn(["upg_15_rpm", "upg_14_rpm"], [], 6, 7, [], 11)
	var e: RaceEngine = t["e"]
	assert_eq(e.state.player(0).progress, 10)
	e.submit(0, {"type": "end_react"})
	assert_eq(e.state.step, RaceStep.SLIPSTREAM)
	var slip: Dictionary = e.options(0)["actions"]["slipstream"]
	assert_eq(slip["boost_choices"], [1, 2, 3])
	assert_eq(int(slip["boost"]), 3)
	assert_false(e.check(0, {"type": "slipstream", "use": true, "boost": 4}).ok, "no such boost")
	var r := e.submit(0, {"type": "slipstream", "use": true, "boost": 1})
	assert_true(r.ok)
	assert_eq(e.state.player(0).progress, 13, "2 + the +1 symbol only")
	var used := F.of_type(r.events, "symbol_used").filter(func(ev: Dictionary) -> bool: return ev["kind"] == "slipstream")
	assert_eq(used.size(), 1, "only the chosen symbol is used")
	assert_eq(int(used[0]["amount"]), 1)

## Heat symbol (advanced rules p. 4): the fallback applies only when the player
## "cannot pay the Heat cost". The engine's own model (README Garage "Heat",
## D10) treats a cost payable after cooldowns as payable and forces it. Direct
## Play must not turn such a payable cost into a free fallback (random basic
## card, no Heat paid).
func test_direct_play_cost_payable_after_cooldown_is_not_a_fallback() -> void:
	# Engine empty, 1 Heat in hand, gear 1: 3 cooldowns + Adrenaline left.
	var t := G.turn(["speed_1"], ["speed_4", "speed_4"], 0, 10, ["upg_27_gas_pedal", "heat"])
	var e: RaceEngine = t["e"]
	assert_eq(e.state.step, RaceStep.REACT)
	assert_true(e.options(0)["actions"]["cooldown"]["ok"], "the cost can be paid after a cooldown")
	var card := G.id_in(e, 0, "hand", "upg_27_gas_pedal")
	var r := e.submit(0, {"type": "direct_play", "card": card})
	assert_eq(F.of_type(r.events, "cost_fallback"), [], "payable cost: no fallback")
	assert_false(card in e.state.player(0).discard, "the Gas Pedal is not thrown away")
