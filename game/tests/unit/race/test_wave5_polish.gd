extends GutTest
## Wave-5 polish helpers: plan forecast counts, plan camera reach, action
## panel order, card tooltips and the Garage help legend.

const PlanSummary := preload("res://presentation/race/plan_summary.gd")
const ChecklistModel := preload("res://presentation/race/checklist_model.gd")


func _card(id: String, kind: String, speeds: Array, symbols: Array = []) -> Dictionary:
	return {"id": id, "def": kind, "kind": kind, "speed": speeds[0] if speeds.size() == 1 else -1, "speeds": speeds,
		"symbols": symbols, "title": kind}


func test_stress_and_plus_are_counted_apart() -> void:
	var hand := [
		_card("a", "speed", [3]), _card("s", "stress", []),
		_card("p", "upgrade", [2], [{"kind": "plus", "amount": 1}]),
	]
	var s := PlanSummary.speed_of(hand, ["a", "s", "p"])
	assert_eq(int(s["stress"]), 1)
	assert_eq(int(s["plus"]), 1)
	assert_eq(int(s["unknown"]), 2)
	assert_eq(Txt.Race.plan_speed(7, 13, 1, 1).contains("surprise"), true, "the + card is named apart")


func test_likely_reach_sums_the_four_best_speeds() -> void:
	var hand := [_card("a", "speed", [1]), _card("b", "speed", [4]), _card("c", "speed", [3]),
		_card("d", "speed", [2]), _card("e", "speed", [4]), _card("h", "heat", [])]
	assert_eq(PlanSummary.likely_reach(hand), 13)
	assert_eq(PlanSummary.likely_reach([_card("a", "speed", [1])]), 8, "never less than 8 spaces")


func test_rows_by_priority_keep_their_order_within_a_group() -> void:
	var rows: Array[Dictionary] = [
		{"key": "a", "state": "disabled"}, {"key": "b", "state": "available"}, {"key": "c", "state": "done"},
		{"key": "d", "state": "required"}, {"key": "e", "state": "available"},
	]
	var keys: Array[String] = []
	for r in ChecklistModel.by_priority(rows):
		keys.append(str(r["key"]))
	assert_eq(keys, ["d", "b", "e", "c", "a"] as Array[String])


func test_speed_card_tooltip_line() -> void:
	assert_eq(Txt.card_speed_line(_card("a", "speed", [3])), "Avance de 3 cases.")
	assert_eq(Txt.card_speed_line(_card("a", "speed", [1])), "Avance de 1 case.")
	assert_eq(Txt.card_speed_line(_card("s", "stress", [])), "")
	assert_eq(Txt.card_speed_line(_card("m", "upgrade", [1, 4])), "", "choice cards explain themselves")


func test_garage_legend_flags_mandatory_symbols() -> void:
	assert_true(Txt.is_symbol_mandatory("heat"))
	assert_false(Txt.is_symbol_mandatory("cooldown"))
	assert_eq(Txt.UI.howto_symbol_label("Rebut", true), "Rebut (obligatoire)")
	assert_eq(Txt.UI.howto_symbol_label("Refroidissement", false), "Refroidissement")
