extends RefCounted
## Mock card wire dictionaries (DESIGN §3.1) for the kit demo.


static func card(id: String, def: String, kind: String, speeds: Array, symbols: Array = [],
		discardable: bool = true) -> Dictionary:
	return {
		"id": id, "def": def, "kind": kind,
		"speed": int(speeds[0]) if speeds.size() == 1 else -1,
		"speeds": speeds, "symbols": symbols, "discardable": discardable, "title": def,
	}


static func sym(kind: String, amount: int = 1) -> Dictionary:
	return {"kind": kind, "amount": amount}


static func speed(n: int, id: String = "") -> Dictionary:
	return card(id if id != "" else "c_s%d" % n, "speed_%d" % n, "speed", [n])


static func heat(id: String = "c_heat") -> Dictionary:
	return card(id, "heat", "heat", [], [], false)


static func stress(id: String = "c_stress") -> Dictionary:
	return card(id, "stress", "stress", [], [], false)


static func basics() -> Array[Dictionary]:
	return [
		speed(1), speed(2), speed(3), speed(4), heat(), stress(),
		card("c_st0", "starter_speed_0", "starter", [0]),
		card("c_st5", "starter_speed_5", "starter", [5]),
	]


static func upgrades() -> Array[Dictionary]:
	return [
		card("u_brakes", "upg_08_brakes", "upgrade", [1, 3]),
		card("u_wing", "upg_44_wing", "upgrade", [4], [sym("heat"), sym("scrap", 2), sym("adjust_limit", 2)]),
		card("u_tyres", "upg_40_tyres", "upgrade", [], [sym("plus"), sym("cooldown"), sym("slipstream"), sym("adjust_limit")]),
		card("u_gas", "upg_28_gas_pedal", "upgrade", [1], [sym("direct_play"), sym("scrap", 5), sym("accelerate")]),
		card("u_susp", "upg_32_suspension", "upgrade", [2], [sym("reduce_stress"), sym("refresh")]),
		card("u_fuel", "upg_22_fuel", "upgrade", [2], [sym("salvage", 2)]),
		card("u_brakes4", "upg_07_brakes", "upgrade", [1, 2, 3, 4], [sym("heat")]),
	]


static func hand() -> Array[Dictionary]:
	return [
		speed(4, "h1"), speed(2, "h2"), stress("h3"), speed(3, "h4"), heat("h5"),
		card("h6", "upg_44_wing", "upgrade", [4], [sym("heat"), sym("scrap", 2), sym("adjust_limit", 2)]),
		speed(1, "h7"),
	]
