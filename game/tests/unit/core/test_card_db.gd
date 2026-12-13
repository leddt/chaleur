extends GutTest
## CardDb catalog and card wire format.

const KEYS := ["def", "kind", "speed", "speeds", "symbols", "discardable", "title"]


func test_basic_cards() -> void:
	assert_eq(CardDb.face("speed_3")["speed"], 3)
	assert_eq(CardDb.face("heat")["kind"], CardKind.HEAT)
	assert_false(CardDb.face("heat")["discardable"])
	assert_false(CardDb.face("stress")["discardable"])
	assert_eq(CardDb.face("stress")["speed"], -1)
	assert_eq(CardDb.face("starter_speed_0")["speed"], 0)
	assert_eq(CardDb.face("starter_speed_5")["kind"], CardKind.STARTER)
	assert_true(CardDb.get_def("starter_heat").is_heat())
	assert_false(CardDb.get_def("starter_speed_5").is_basic_speed(), "starters are not Speed cards for flips")


func test_face_shape() -> void:
	for id in CardDb.all_ids():
		var f := CardDb.face(id)
		assert_eq(f.keys(), KEYS, id)
		assert_eq(f["title"], id)
		for s: Dictionary in f["symbols"]:
			assert_true(str(s["kind"]) in SymbolKind.ALL, "%s symbol %s" % [id, s["kind"]])


func test_garage_designs_and_pools() -> void:
	var designs := CardDb.all_ids().filter(func(id: String) -> bool: return id.begins_with("upg_"))
	assert_eq(designs.size(), 48)
	assert_eq(CardDb.pool_designs(CardDb.POOL_REGULAR).size(), 17)
	assert_eq(CardDb.pool_designs(CardDb.POOL_ADVANCED).size(), 31)
	assert_eq(CardDb.pool_cards(true, false).size(), 34)
	assert_eq(CardDb.pool_cards(false, true).size(), 62)
	assert_eq(CardDb.pool_cards(true, true).size(), 96)
	for id: String in designs:
		assert_false(CardDb.get_def(id).printed_title.is_empty(), id)


func test_garage_spot_checks() -> void:
	var brakes := CardDb.face("upg_07_brakes")
	assert_eq(brakes["speeds"], [1, 2, 3, 4])
	assert_eq(brakes["speed"], -1)
	assert_eq(brakes["symbols"], [{"kind": "heat", "amount": 1}])
	assert_eq(CardDb.face("upg_46_wing")["symbols"], [{"kind": "heat", "amount": 2}, {"kind": "adjust_limit", "amount": 3}])
	assert_eq(CardDb.face("upg_36_tyres")["symbols"][1], {"kind": "adjust_limit", "amount": -1})
	assert_eq(CardDb.face("upg_02_4wd")["speeds"], [])
	assert_eq(CardDb.face("upg_17_heat")["kind"], CardKind.HEAT)
	assert_false(CardDb.face("upg_48_heat")["discardable"])
	assert_eq(CardDb.get_def("upg_28_gas_pedal").category, "gas_pedal")
	assert_eq(CardDb.get_def("upg_01_4wd").pool, CardDb.POOL_REGULAR)
	assert_eq(CardDb.get_def("upg_47_4wd").pool, CardDb.POOL_ADVANCED)
	assert_true(SymbolKind.is_mandatory(SymbolKind.SCRAP))
	assert_false(SymbolKind.is_mandatory(SymbolKind.ACCELERATE))
