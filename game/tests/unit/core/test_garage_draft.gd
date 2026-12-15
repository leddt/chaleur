extends GutTest
## rules-garage §7 scenarios 1–8 (draft, quick start, options validation) and
## regressions D8, D9.

const F := preload("res://tests/support/core_fixture.gd")


func _engine(players: int, regular := true, advanced := false, quick := false) -> RaceEngine:
	return RaceEngine.create(F.garage_config(players, regular, advanced, quick), F.track())


func _pick(e: RaceEngine, index: int = 0) -> CmdResult:
	var g := e.state.garage
	return e.submit(g.picker(), {"type": "draft_pick", "card": g.market[index]})


func test_01_two_players_regular() -> void:
	var e := _engine(2)
	var g := e.state.garage
	assert_eq(e.state.phase, RacePhase.DRAFT)
	assert_eq(g.market.size(), 5)
	assert_eq(g.picker(), e.state.grid_order[1], "round 1: last car picks first")
	var first_market := g.market.duplicate()
	assert_true(_pick(e).ok)
	var r := _pick(e)
	assert_eq(F.types(r.events).slice(0, 3), ["draft_pick", "draft_discard", "draft_round"])
	assert_eq(g.discard.size(), 3, "leftovers discarded")
	assert_eq(F.of_type(r.events, "draft_discard")[0]["cards"].size(), 3)
	assert_eq(g.round_number, 2)
	assert_eq(g.market.size(), 5)
	for id in g.market:
		assert_false(id in first_market, "round 2 market is new")
	assert_eq(g.picker(), e.state.grid_order[0], "round 2: pole picks first")
	_pick(e)
	_pick(e)
	assert_eq(g.round_number, 3)
	assert_eq(g.picker(), e.state.grid_order[1], "round 3: last car picks first")
	_pick(e)
	r = _pick(e)
	assert_eq(F.of_type(r.events, "draft_done").size(), 1)
	assert_eq(e.state.phase, RacePhase.GARAGE_REVIEW)
	assert_eq(g.discard.size(), 9)


func test_02_six_players_never_short() -> void:
	var e := _engine(6)
	var sizes: Array[int] = []
	while e.state.phase == RacePhase.DRAFT:
		if e.state.garage.pick_index == 0:
			sizes.append(e.state.garage.market.size())
		_pick(e)
	assert_eq(sizes, [9, 9, 9])
	assert_eq(e.state.garage.deck.size(), 34 - 27)
	for p in 6:
		assert_eq(e.state.garage.drafted_by(p).size(), 3)


func test_03_solo_draft() -> void:
	var e := _engine(1)
	assert_eq(e.state.garage.market.size(), 4)
	for _i in 3:
		assert_eq(e.pending_players(), [0])
		assert_true(_pick(e).ok)
	assert_eq(e.state.garage.drafted_by(0).size(), 3)
	assert_eq(e.state.phase, RacePhase.GARAGE_REVIEW)


func test_04_pick_validation() -> void:
	var e := _engine(2)
	var g := e.state.garage
	var picker := g.picker()
	var other := 1 - picker
	assert_eq(e.check(other, {"type": "draft_pick", "card": g.market[0]}).reason, &"not_your_pick")
	assert_eq(e.check(picker, {"type": "draft_pick", "card": "nope"}).reason, &"card_not_in_market")
	var taken: String = g.market[0]
	_pick(e)
	assert_eq(e.check(picker, {"type": "draft_pick", "card": g.market[0]}).reason, &"not_your_pick", "no second pick")
	assert_eq(e.check(other, {"type": "draft_pick", "card": taken}).reason, &"card_not_in_market", "claimed")
	assert_eq(e.check(other, {"type": "plan", "gear": 1, "cards": []}).reason, &"wrong_phase")


func test_05_decks_after_draft() -> void:
	var e := _engine(3)
	F.draft_all(e)
	assert_eq(e.pending_players(), [0, 1, 2])
	assert_true(e.submit(1, {"type": "garage_ready"}).ok)
	assert_eq(e.check(1, {"type": "garage_ready"}).reason, &"already_ready")
	assert_eq(e.pending_players(), [0, 2])
	e.submit(0, {"type": "garage_ready"})
	var r := e.submit(2, {"type": "garage_ready"})
	assert_eq(e.state.phase, RacePhase.PLAN)
	assert_eq(F.of_type(r.events, "draw").size(), 3)
	assert_eq(F.of_type(r.events, "round_started").size(), 1)
	for p in 3:
		var ps := e.state.player(p)
		assert_eq(ps.hand.size(), 7)
		var defs := F.def_ids(e, ps.hand + ps.deck)
		assert_eq(defs.size(), 18)
		assert_eq(defs.filter(func(d: String) -> bool: return d.begins_with("speed_")).size(), 12)
		assert_eq(defs.count("stress"), 3)
		for s in CardDb.STARTER_IDS:
			assert_false(s in defs, s)
		for id in e.state.garage.drafted_by(p):
			assert_true(id in ps.hand + ps.deck, "drafted card in deck")


func test_06_quick_start_regular_only() -> void:
	var e := _engine(4, true, true, true)
	assert_eq(e.state.phase, RacePhase.PLAN, "no draft, no review")
	assert_eq(F.types(e.setup_events()).count("draft_round"), 0)
	assert_true(e.state.garage.quick_start)
	var seen := {}
	for p in 4:
		var ups := e.state.garage.drafted_by(p)
		assert_eq(ups.size(), 3)
		for id in ups:
			assert_false(seen.has(id), "distinct cards")
			seen[id] = true
			assert_eq(e.state.def_of(id).pool, CardDb.POOL_REGULAR, "D9: Regular only")
			assert_true(id in e.state.player(p).hand + e.state.player(p).deck)


func test_07_no_pool_rejected() -> void:
	var c := F.garage_config(2, false, false)
	assert_eq(RaceEngine.config_error(c, F.track()), "garage_pool", "D8")
	assert_null(RaceEngine.create(c, F.track()))
	assert_not_null(RaceEngine.create(F.garage_config(2, false, false, true), F.track()), "quick start ignores pools")
	assert_not_null(RaceEngine.create(F.garage_config(2, false, true), F.track()), "advanced only")


func test_08_snapshot_mid_round_two() -> void:
	var e := _engine(3, true, true)
	for _i in 4:
		_pick(e)
	assert_eq(e.state.garage.round_number, 2)
	var json := JSON.stringify(e.snapshot(RaceEngine.OMNISCIENT))
	var copy := RaceEngine.from_snapshot(JSON.parse_string(json))
	assert_eq(copy.state.garage.to_dict(), e.state.garage.to_dict())
	assert_eq(copy.state.phase, RacePhase.DRAFT)
	assert_eq(JSON.stringify(_pick(copy).events), JSON.stringify(_pick(e).events))
	var view := e.snapshot(0)
	assert_eq(view["garage"]["market"].size(), e.state.garage.market.size())
	assert_eq(view["garage"]["deck_count"], e.state.garage.deck.size())
	assert_false(JSON.stringify(view).contains("\"deck\":"), "garage deck order stays secret")


func test_draft_options_and_events() -> void:
	var e := _engine(2)
	var ev := F.of_type(e.setup_events(), "draft_round")[0]
	assert_eq(ev["round"], 1)
	assert_eq(ev["market"].size(), 5)
	assert_eq(ev["picker"], e.state.garage.picker())
	var picker := e.state.garage.picker()
	var o := e.options(picker)
	assert_true(o["waiting"])
	assert_true(o["actions"]["draft_pick"]["ok"])
	assert_eq(o["actions"]["garage_ready"]["reason"], "wrong_phase")
	var draft: Dictionary = o["garage"]["draft"]
	assert_eq(draft["round"], 1)
	assert_eq(draft["rounds"], 3)
	assert_eq(draft["picker"], picker)
	assert_eq(draft["order"], e.state.garage.order)
	assert_eq(e.options(1 - picker)["actions"]["draft_pick"]["reason"], "not_your_pick")
	var r := _pick(e)
	var pick := F.of_type(r.events, "draft_pick")[0]
	assert_eq(pick["p"], picker)
	assert_eq(pick["next"], 1 - picker)
	assert_eq(pick["card"]["kind"] in [CardKind.UPGRADE, CardKind.HEAT], true)
	assert_null(F.engine(1).options(0)["garage"], "no garage section when the module is off")
