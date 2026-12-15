extends GutTest
## Race widgets fixed after review: Speed formula order, forecast rows,
## Boost note, hand owner tag placement, action panel height cap.

const PlayedStrip := preload("res://presentation/race/played_strip.gd")
const ForecastPanel := preload("res://presentation/race/forecast_panel.gd")
const ResolveForecast := preload("res://presentation/race/resolve_forecast.gd")
const RaceHud := preload("res://presentation/race/race_hud.gd")
const ActionPanel := preload("res://presentation/race/action_panel.gd")


func _card(id: String, def: String, speed: int) -> Dictionary:
	return {"id": id, "def": def, "kind": "stress" if def == "stress" else "speed", "speed": speed,
		"speeds": [speed] if speed >= 0 else [], "symbols": [], "title": def}


func test_speed_formula_follows_the_card_order() -> void:
	var strip := PlayedStrip.new()
	add_child_autofree(strip)
	strip.begin(0, "Léa", Palette.player_color(0))
	strip.add_cards([_card("s1", "stress", -1), _card("z", "starter_speed_0", 0), _card("s2", "stress", -1),
		_card("v3", "speed_3", 3)], true)
	strip.mark_resolved("s1", 3, false, "f1")
	strip.mark_resolved("s2", 2, false, "f2")
	var parts: Array = [{"source": "z", "value": 0}, {"source": "v3", "value": 3}, {"source": "f1", "value": 3},
		{"source": "adrenaline", "value": 1}, {"source": "f2", "value": 2}]
	var ordered := strip.in_card_order(parts)
	var values: Array = ordered.map(func(p: Dictionary) -> int: return int(p["value"]))
	assert_eq(values, [3, 0, 2, 3, 1], "Stress(3), Départ 0, Stress(2), Vitesse 3, then Adrenaline")


func test_forecast_warns_over_a_speed_range() -> void:
	var panel := ForecastPanel.new()
	add_child_autofree(panel)
	var rows: Array[Dictionary] = [{"number": 1, "limit": 5, "speed": 8, "heat": 3, "spin": false, "heat_low": 0, "spin_low": false}]
	panel.show_forecast(rows, "Vitesse 2 à 8", true, false)
	assert_true(panel.visible)
	var texts := _texts(panel)
	assert_true(texts.has("Virage 1 · limite 5 · 0 à 3 Chaleur"), str(texts))
	assert_false(texts.any(func(t: String) -> bool: return t.contains("sans frais")), "never green 'sans frais' when the high end costs")


func test_boost_note_names_the_worst_corner() -> void:
	var calm: Array[Dictionary] = [{"number": 1, "heat": 0, "spin": false}]
	var hot: Array[Dictionary] = [{"number": 1, "heat": 1, "spin": false}, {"number": 2, "heat": 3, "spin": false}]
	var spin: Array[Dictionary] = [{"number": 1, "heat": 2, "spin": false}, {"number": 2, "heat": 4, "spin": true}]
	assert_string_contains(ResolveForecast.boost_note(calm), "sans frais")
	assert_string_contains(ResolveForecast.boost_note(hot), "virage 2 jusqu'à −3 Chaleur")
	assert_string_contains(ResolveForecast.boost_note(spin), "tête-à-queue possible au virage 2")
	assert_string_contains(ResolveForecast.boost_note([] as Array[Dictionary]), "aucun virage")


func test_owner_tag_stays_inside_the_cockpit() -> void:
	var hud := RaceHud.new()
	add_child_autofree(hud)
	hud.cockpit.set_hand_owner("Main de Max", Palette.player_color(1))
	await wait_physics_frames(2)
	var cockpit_top := hud.cockpit.get_global_rect().position.y
	var tag: Control = hud.cockpit.hand_area.get_child(hud.cockpit.hand_area.get_child_count() - 1)
	assert_true(tag.visible)
	assert_gte(tag.get_global_rect().position.y, cockpit_top - 1.0, "the tag never sits on the strip above")
	hud.cockpit.set_cover("Main de Max — afficher")
	assert_false(tag.visible, "the cover already names the hand")


func test_tall_action_panel_moves_the_board_area() -> void:
	var hud := RaceHud.new()
	add_child_autofree(hud)
	hud.action.show_header("Étape 5", "Réaction", "Texte")
	for i in 12:
		hud.action.add_line("Ligne %d" % i)
	await wait_physics_frames(3)
	var panel := hud.action.get_rect()
	assert_lte(panel.size.y, 720.0 - 52.0, "the body scrolls instead of covering everything")
	hud.update_insets()
	assert_false(hud._insets.is_equal_approx(Vector4(RaceHud.LEFT, 52, 0, 200)), "board insets follow the panel")


func _texts(node: Node) -> Array:
	var out: Array = []
	for c in node.find_children("*", "Label", true, false):
		out.append((c as Label).text)
	return out


func test_shifter_shows_no_heat_markers_outside_a_plan() -> void:
	var hud := RaceHud.new()
	add_child_autofree(hud)
	var shifter: GearShifter = hud.cockpit.shifter
	shifter.set_current(3)
	assert_eq(shifter.cost_of(1), 0, "no stale double-shift marker after the plan")
	shifter.set_options([{"gear": 1, "ok": true, "cost": 1}, {"gear": 4, "ok": true, "cost": 0}])
	hud.cockpit.clear_shift_costs()
	for g in range(1, 5):
		assert_eq(shifter.cost_of(g), 0)
