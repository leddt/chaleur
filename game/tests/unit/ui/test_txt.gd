extends GutTest
## French text coverage: steps, reasons, events, cards, help. No key or English leaks.

const NAMES := ["Léa", "Max", "Zoé"]
## Reason keys the engine emits today (game/core) — each must have its own sentence.
const ENGINE_REASONS := [
	"adrenaline_used", "already_planned", "bad_args", "boost_used", "card_not_in_hand",
	"cluttered_must_play_all", "duplicate_card", "finished", "gear_jump_too_big",
	"heat_not_playable", "invalid_gear", "mandatory_left", "need_heat", "no_adrenaline",
	"no_cooldown", "no_heat_in_hand", "no_speed_card", "not_discardable", "not_heat_card",
	"not_planned", "not_your_turn", "race_finished", "unknown_command", "unknown_player",
	"wrong_card_count", "wrong_phase", "wrong_step",
	"cluttered", "no_car_ahead", "no_corner", "nothing_to_discard", "nothing_to_do",
	"not_last", "would_cross_finish", "player_count", "track",
]
const ENGLISH := "\\b(the|and|you|your|card|cards|speed|heat|turn|player|corner|cooldown|slipstream|step|skipped|null)\\b"

var _english := RegEx.create_from_string("(?i)" + ENGLISH)


func _assert_french(text: String, context: String) -> void:
	assert_ne(text.strip_edges(), "", "%s: empty" % context)
	assert_eq(text.find("{"), -1, "%s: unfilled placeholder in '%s'" % [context, text])
	var plain := Txt.strip_bbcode(text)
	assert_null(_english.search(plain), "%s: English leak in '%s'" % [context, plain])


func test_nine_steps_have_names_and_descriptions() -> void:
	assert_eq(Txt.STEPS.size(), 9)
	for i in Txt.STEPS.size():
		var key := Txt.STEPS[i]
		assert_eq(Txt.step_number(key), i + 1, key)
		assert_ne(Txt.step_name(key), "Étape", key)
		assert_ne(Txt.step_title(key), "Étape", key)
		_assert_french(Txt.step_description(key), key)
		assert_eq(Txt.step_name(i + 1), Txt.step_name(key), "number lookup %d" % (i + 1))


func test_engine_step_strings_map_to_tracker_steps() -> void:
	for step: String in RaceStep.ORDER:
		assert_gt(Txt.step_number(step), 2, step)
	assert_eq(Txt.step_number(RaceStep.REVEAL_COSTS), 3)
	assert_eq(Txt.step_number(RaceStep.REVEAL_CHOICE), 3)
	assert_eq(Txt.step_name("SLIPSTREAM"), "Aspiration")


func test_engine_reasons_have_dedicated_sentences() -> void:
	for key: String in ENGINE_REASONS:
		assert_true(Txt.has_reason(key), "missing reason '%s'" % key)
		var text := Txt.reason(key)
		assert_ne(text, key)
		_assert_french(text, key)


func test_reason_keys_documented_by_core_have_sentences() -> void:
	var text := FileAccess.get_file_as_string("res://core/README.md")
	if text == "":
		pending("core/README.md not available")
		return
	var section := text.get_slice("## Reason keys", 1).get_slice("## `options", 0)
	var re := RegEx.create_from_string("(?m)^\\| `([a-z_]+)`")
	var keys := re.search_all(section)
	assert_gt(keys.size(), 20, "parsed the reason tables")
	for m: RegExMatch in keys:
		assert_true(Txt.has_reason(m.get_string(1)), "no sentence for documented reason '%s'" % m.get_string(1))


func test_reason_args_and_fallbacks() -> void:
	assert_eq(Txt.reason(&"need_heat", {"amount": 2}), "Il faut 2 Chaleur dans ton moteur.")
	assert_eq(Txt.reason(&"wrong_card_count", {"need": 3, "got": 1}), "Joue exactement 3 cartes (tu en as choisi 1).")
	assert_eq(Txt.reason(&"select_cards", {"left": 1}), "Choisis encore 1 carte.")
	_assert_french(Txt.reason(&"wrong_card_count"), "wrong_card_count without args")
	_assert_french(Txt.reason(&"wrong_card_count", {"need": 3}), "wrong_card_count partial args")
	var unknown := Txt.reason(&"some_future_key")
	assert_eq(unknown, "Action impossible pour le moment.")
	for key: String in Txt.Reasons.keys():
		_assert_french(Txt.reason(key), key)


func test_every_event_type_has_a_sentence() -> void:
	var samples := _sample_events()
	for type: String in Txt.event_types():
		assert_true(samples.has(type), "no sample for %s" % type)
		var text := Txt.event(samples.get(type, {"type": type}), NAMES, [Palette.player_color(0), Palette.player_color(1)])
		_assert_french(text, type)
		assert_eq(Txt.strip_bbcode(text).find(type), -1, "%s: type leaks" % type)


func test_events_survive_missing_fields() -> void:
	for type: String in Txt.event_types():
		_assert_french(Txt.event({"type": type}, NAMES), type + " (bare)")
	_assert_french(Txt.event({"type": "brand_new_event"}, NAMES), "unknown type")


func test_event_sentences_read_well() -> void:
	var corner := {"type": "corner", "p": 0, "corner_number": 2, "limit": 3, "speed": 6, "excess": 3, "heat_paid": 3, "ok": true}
	assert_eq(Txt.event_plain(corner, NAMES), "Virage 2 (limite 3) : Léa passe à 6 — −3 Chaleur.")
	var move := {"type": "move", "p": 1, "from": {"progress": 4, "spot": 0}, "to": {"progress": 9, "spot": 1}, "cause": "reveal"}
	assert_eq(Txt.event_plain(move, NAMES), "Max avance de 5 cases.")
	var skipped := {"type": "step", "p": 0, "step": "SLIPSTREAM", "status": "skipped", "reason": "no_car_ahead"}
	assert_string_contains(Txt.event_plain(skipped, NAMES), "Étape 6 · Aspiration — sautée")


func test_card_titles_cover_the_catalog() -> void:
	for id: String in CardDb.all_ids():
		var title := Txt.card_title(id)
		assert_false(title in ["Carte", "Amélioration"], "generic title for %s" % id)
		_assert_french(title, id)


func test_card_rules_from_symbols() -> void:
	for id: String in CardDb.all_ids():
		var face := CardDb.face(id)
		var rules := Txt.card_rules(face)
		if not (face["symbols"] as Array).is_empty() or face["kind"] in ["heat", "stress"]:
			_assert_french(rules, "rules of %s" % id)
	for kind: String in SymbolKind.ALL:
		assert_ne(Txt.symbol_name(kind), "Symbole", kind)
		_assert_french(Txt.symbol_description(kind, 2), kind)
	assert_string_contains(Txt.symbol_description("adjust_limit", -1), "baisse de 1")
	assert_string_contains(Txt.symbol_description("slipstream", 2), "4 cases")


func test_help_pages_and_glossary() -> void:
	var pages := Txt.help_pages()
	assert_eq(pages.size(), 2 + 9 + 4)
	for p: Dictionary in pages:
		_assert_french(str(p["title"]), str(p["id"]))
		_assert_french(str(p["body"]), str(p["id"]))
	for key: String in Txt.STEPS:
		assert_false(Txt.help_page(Txt.help_page_for_step(key)).is_empty(), key)
	for id: String in ["overview", "round", "heat", "corners", "slipstream", "garage"]:
		assert_false(Txt.help_page(id).is_empty(), id)
	var glossary := Txt.glossary()
	assert_gt(glossary.size(), 15)
	for entry: Dictionary in glossary:
		_assert_french(str(entry["definition"]), str(entry["term"]))


func test_formatting_helpers() -> void:
	assert_eq(Txt.ordinal(1), "1er")
	assert_eq(Txt.ordinal(3), "3e")
	assert_eq(Txt.gear_name(1), "1re")
	assert_eq(Txt.round_label(4, 2, 3), "Manche 4 · Tour de piste 2/3")
	assert_eq(Txt.strip_bbcode("[color=#ffffff][b]Léa[/b][/color] avance"), "Léa avance")


func _sample_events() -> Dictionary:
	var pos := {"progress": 3, "spot": 0}
	var card := CardDb.face("speed_3")
	var upgrade := CardDb.face("upg_44_wing")
	return {
		"race_started": {"type": "race_started", "order": [1, 0], "positions": {}},
		"draft_round": {"type": "draft_round", "round": 2},
		"draft_pick": {"type": "draft_pick", "p": 0, "card": upgrade},
		"draft_done": {"type": "draft_done"},
		"round_started": {"type": "round_started", "round": 3, "order": [0, 1]},
		"plan_submitted": {"type": "plan_submitted", "p": 1},
		"plan_withdrawn": {"type": "plan_withdrawn", "p": 1},
		"plans_revealed": {"type": "plans_revealed", "gears": {0: {"from": 2, "to": 4, "heat_paid": 1}, 1: {"from": 3, "to": 3, "heat_paid": 0}}, "order": [0, 1], "adrenaline": [1]},
		"turn_started": {"type": "turn_started", "p": 0, "index": 0, "count": 2},
		"step": {"type": "step", "p": 0, "step": "REACT", "status": "active"},
		"cards_revealed": {"type": "cards_revealed", "p": 0, "cards": [card, CardDb.face("stress")]},
		"flip": {"type": "flip", "p": 0, "cause": "stress", "source": "p0_c01", "discarded": [CardDb.face("heat")], "result": card, "reshuffled": true},
		"speed_chosen": {"type": "speed_chosen", "p": 0, "card": CardDb.face("upg_08_brakes"), "speed": 3},
		"cost_paid": {"type": "cost_paid", "p": 0, "card": upgrade, "amount": 1},
		"cost_fallback": {"type": "cost_fallback", "p": 0, "card": upgrade, "replacement": card},
		"speed_total": {"type": "speed_total", "p": 0, "speed": 9, "parts": []},
		"move": {"type": "move", "p": 0, "from": pos, "to": {"progress": 8, "spot": 1}, "path": [4, 5, 6, 7, 8], "cause": "boost"},
		"blocked": {"type": "blocked", "p": 0, "wanted": {"progress": 9, "spot": 0}, "landed": {"progress": 8, "spot": 1}},
		"heat_paid": {"type": "heat_paid", "p": 1, "amount": 2, "cause": "corner"},
		"cooldown": {"type": "cooldown", "p": 1, "amount": 1},
		"adrenaline_used": {"type": "adrenaline_used", "p": 1},
		"symbol_used": {"type": "symbol_used", "p": 0, "card": upgrade, "symbol": 1, "kind": "salvage"},
		"slipstream": {"type": "slipstream", "p": 0, "used": true},
		"corner": {"type": "corner", "p": 0, "corner_number": 1, "limit": 4, "speed": 4, "excess": 0, "heat_paid": 0, "ok": true},
		"spin_out": {"type": "spin_out", "p": 0, "corner_number": 2, "back_to": pos, "stress": 2, "gear_before": 4},
		"cluttered": {"type": "cluttered", "p": 1},
		"discard": {"type": "discard", "p": 0, "cards": [card]},
		"draw": {"type": "draw", "p": 0, "count": 3, "reshuffled": false},
		"gear_set": {"type": "gear_set", "p": 0, "gear": 1, "cause": "spin_out"},
		"lap": {"type": "lap", "p": 0, "lap": 2},
		"finish_crossed": {"type": "finish_crossed", "p": 0},
		"ranks": {"type": "ranks", "ranks": [{"p": 0, "rank": 1}, {"p": 1, "rank": 2}]},
		"race_finished": {"type": "race_finished", "ranking": [0, 1]},
		"draft_discard": {"type": "draft_discard", "round": 1, "cards": [upgrade, CardDb.face("upg_01_4wd")]},
		"garage_ready": {"type": "garage_ready", "p": 1},
		"direct_play": {"type": "direct_play", "p": 0, "card": upgrade},
		"refresh": {"type": "refresh", "p": 0, "cards": [upgrade]},
		"refresh_toggled": {"type": "refresh_toggled", "p": 0, "card": "g_c01", "symbol": 1, "on": false},
	}


func test_elision_before_vowel_names() -> void:
	var Ev := preload("res://ui/text/txt_events.gd")
	assert_eq(Ev.de("Inès"), "d'Inès")
	assert_eq(Ev.de("Éloi"), "d'Éloi")
	assert_eq(Ev.de("Hugo"), "d'Hugo")
	assert_eq(Ev.de("Léa"), "de Léa")
	var text := Txt.event_plain({"type": "speed_total", "p": 0, "speed": 7}, ["Inès"])
	assert_false(text.contains("de Inès"), text)
