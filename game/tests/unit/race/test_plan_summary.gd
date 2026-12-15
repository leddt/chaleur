extends GutTest
## Plan screen summary: Speed range with unknown Stress / "+", gear options, forecast rows.

const PlanSummary := preload("res://presentation/race/plan_summary.gd")


func _card(id: String, kind: String, speed: int, speeds: Array = [], symbols: Array = []) -> Dictionary:
	return {"id": id, "def": kind, "kind": kind, "speed": speed, "speeds": speeds if not speeds.is_empty() else ([speed] if speed >= 0 else []),
		"symbols": symbols, "title": kind}


func _hand() -> Array:
	return [
		_card("a", "speed", 3), _card("b", "speed", 4), _card("s", "stress", -1),
		_card("h", "heat", -1), _card("m", "upgrade", -1, [1, 4]),
		_card("p", "upgrade", 2, [2], [{"kind": "plus", "amount": 1}]),
	]


func _opts() -> Dictionary:
	return {"current_gear": 2, "planned": false, "playable": ["a", "b", "s", "m", "p"], "heat_cards": ["h"],
		"gears": [
			{"gear": 1, "ok": true, "cost": 0, "cards_required": 1, "cluttered": false},
			{"gear": 2, "ok": true, "cost": 0, "cards_required": 2, "cluttered": false},
			{"gear": 3, "ok": true, "cost": 0, "cards_required": 3, "cluttered": false},
			{"gear": 4, "ok": true, "cost": 1, "cards_required": 4, "cluttered": false},
		]}


func test_known_cards_give_exact_speed() -> void:
	var s := PlanSummary.compute(_opts(), _hand(), ["a", "b"], 2)
	assert_eq(s["low"], 7)
	assert_eq(s["high"], 7)
	assert_eq(s["unknown"], 0)
	assert_eq(s["required"], 2)
	assert_eq(s["left"], 0)
	assert_eq(s["cost"], 0)


func test_stress_and_plus_widen_the_range() -> void:
	var s := PlanSummary.compute(_opts(), _hand(), ["a", "s", "p"], 3)
	assert_eq(s["unknown"], 2, "one Stress + one '+' symbol")
	assert_eq(s["low"], 3 + 2 + 2, "unknown flips count 1 each at least")
	assert_eq(s["high"], 3 + 2 + 8, "and 4 each at most")


func test_multi_speed_card_spans_its_values() -> void:
	var s := PlanSummary.compute(_opts(), _hand(), ["m"], 1)
	assert_eq(s["low"], 1)
	assert_eq(s["high"], 4)


func test_gear_cost_and_cards_left() -> void:
	var s := PlanSummary.compute(_opts(), _hand(), ["a"], 4)
	assert_eq(s["cost"], 1, "double shift Heat from options")
	assert_eq(s["left"], 3)
	assert_eq(s["current_gear"], 2)


func test_heat_is_unplayable_unless_cluttered() -> void:
	assert_eq(PlanSummary.unplayable_ids(_opts(), _hand(), false), ["h"] as Array[String])
	assert_eq(PlanSummary.unplayable_ids(_opts(), _hand(), true), [] as Array[String])


func test_corner_rows_stop_at_the_spin_out() -> void:
	var preview := {"corners": [
		{"corner_number": 2, "limit": 3, "speed": 6, "excess": 3},
		{"corner_number": 3, "limit": 4, "speed": 6, "excess": 2},
		{"corner_number": 4, "limit": 5, "speed": 6, "excess": 1},
	], "spin_out": true, "spin_corner": 3, "heat": 4}
	var rows := PlanSummary.corner_rows(preview)
	assert_eq(rows.size(), 2)
	assert_eq(rows[0]["heat"], 3)
	assert_false(rows[0]["spin"])
	assert_true(rows[1]["spin"])


func test_corner_rows_without_excess_cost_nothing() -> void:
	var rows := PlanSummary.corner_rows({"corners": [{"corner_number": 1, "limit": 7, "speed": 5, "excess": -2}]})
	assert_eq(rows[0]["heat"], 0)


func test_texts_are_french_and_plain() -> void:
	assert_eq(Txt.Race.gear_summary(3, 3), "Rapport 3 → 3 cartes")
	assert_eq(Txt.Race.plan_speed(7, 7, 0), "Vitesse 7")
	assert_string_contains(Txt.Race.plan_speed(6, 12, 2), "Stress ?")
	assert_eq(Txt.Race.corner_forecast(2, 3, 2, false), "Virage 2 · limite 3 · −2 Chaleur")
	assert_string_contains(Txt.Race.corner_forecast(2, 3, 0, true), "tête-à-queue")


func test_corner_range_rows_check_the_highest_speed() -> void:
	# Review: 'Vitesse 2 à 8' showed a green 'sans frais' at the lowest Speed only.
	var low := {"corners": [{"corner_number": 1, "limit": 5, "speed": 2, "excess": -3}], "spin_out": false}
	var high := {"corners": [{"corner_number": 1, "limit": 5, "speed": 8, "excess": 3},
		{"corner_number": 2, "limit": 3, "speed": 8, "excess": 5}], "spin_out": true, "spin_corner": 2}
	var rows := PlanSummary.corner_range_rows(low, high)
	assert_eq(rows.size(), 2, "corners only reached at the highest Speed are listed")
	assert_eq([rows[0]["heat_low"], rows[0]["heat"]], [0, 3])
	assert_true(rows[1]["spin"])
	assert_false(rows[1]["spin_low"])
	assert_true(PlanSummary.risky(rows))
	assert_eq(Txt.Race.corner_forecast(1, 5, 3, false, 0), "Virage 1 · limite 5 · 0 à 3 Chaleur")
	assert_string_contains(Txt.Race.corner_forecast(2, 3, 5, true, 0, false), "ou tête-à-queue")
	assert_eq(Txt.Race.corner_forecast(1, 5, 0, false, 0), "Virage 1 · limite 5 · sans frais")


func test_french_elision_before_vowels() -> void:
	assert_eq(Txt.Race.de("Inès"), "d'Inès")
	assert_eq(Txt.Race.de("Hugo"), "d'Hugo")
	assert_eq(Txt.Race.de("Max"), "de Max")
	assert_eq(Txt.Race.turn_title("Inès"), "Tour d'Inès")
	assert_eq(Txt.Race.hand_owner("Inès"), "Main d'Inès")
	assert_eq(Txt.Race.hand_cover("Léa"), "Main de Léa — afficher")
	assert_eq(Txt.Race.plan_title("Éloi"), "Plan d'Éloi")
	assert_eq(Txt.Race.handoff_plan_title("Inès"), "Au tour d'Inès de planifier")
	assert_eq(Txt.Race.winner_sub("Inès"), "Victoire d'Inès !")


func test_skipped_step_caption() -> void:
	assert_eq(Txt.Race.skipped_caption("Aspiration", "no_car_ahead"), "Étape Aspiration sautée · personne juste devant")
