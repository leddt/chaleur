extends GutTest
## Every event the engine really emits (all-bot races, Garage draft / quick
## start / advanced, multi-lap) has a dedicated French sentence with no
## placeholder left, and captions never leak placeholders either.

const BotRace := preload("res://tests/support/bot_race.gd")
const SaveCodec := preload("res://session/save_codec.gd")
const NAMES := ["Léa", "Max", "Zoé", "Hugo", "Inès", "Noah"]
## [players, laps, seed, garage, track shape]
const RUNS: Array = [
	[4, 2, 101, "regular", BotRace.ORSAINVILLE], [5, 1, 102, "advanced", BotRace.ORSAINVILLE],
	[3, 2, 103, "quick", BotRace.LIMOILOU], [6, 1, 104, "off", BotRace.LIMOILOU],
	[4, 1, 8, "regular", BotRace.LIMOILOU], [4, 1, 15, "advanced", BotRace.LIMOILOU],
	[4, 1, 22, "advanced", BotRace.LIMOILOU], [2, 3, 105, "advanced", BotRace.ORSAINVILLE],
]

var _unnamed := RegEx.create_from_string("\\bune carte\\b")
var _english := RegEx.create_from_string("(?i)\\b(the|and|you|your|card|cards|speed|heat|turn|player|corner|cooldown|slipstream|step|skipped|null|upgrade)\\b")


func test_every_emitted_event_reads_in_french() -> void:
	var seen := {}
	var checked := 0
	for run: Array in RUNS:
		var e := RaceEngine.create(BotRace.config(run[0], run[1], run[2], run[3]), BotRace.track(run[4], run[1]))
		var levels: Array[int] = []
		for i in int(run[0]):
			levels.append([0, 1, 2, 1][i % 4])
		var result := BotRace.run(e, levels)
		assert_true(result["finished"], "race %s finished" % [run])
		var events: Array[Dictionary] = result["events"]
		var cards := {}
		SaveCodec.remember_cards(cards, events)
		for ev in events:
			var type := str(ev["type"])
			seen[type] = true
			if not Txt.has_event(type):
				fail_test("no dedicated sentence for '%s'" % type)
				continue
			var text := Txt.event(ev, NAMES, [], cards)
			var plain := Txt.strip_bbcode(text)
			assert_eq(text.find("{"), -1, "%s: placeholder in %s" % [type, text])
			assert_null(_unnamed.search(plain), "%s: unnamed card in '%s'" % [type, plain])
			assert_null(_english.search(plain), "%s: English in '%s'" % [type, plain])
			assert_eq(plain.find("_"), -1, "%s: internal id in '%s'" % [type, plain])
			var caption := Txt.caption(ev, NAMES, cards)
			assert_eq(caption.find("{"), -1, "%s caption" % type)
			assert_eq(caption.find("["), -1, "%s caption is plain" % type)
			checked += 1
	assert_gt(checked, 5000)
	for type: String in seen:
		assert_true(type in Txt.event_types(), "%s listed in Txt.event_types()" % type)
	for type in ["draft_round", "draft_pick", "draft_discard", "draft_done", "garage_ready", "symbol_used",
			"cost_paid", "speed_chosen", "direct_play", "refresh", "lap", "spin_out", "slipstream"]:
		assert_true(seen.has(type), "the runs exercised %s" % type)


func test_every_listed_type_has_its_own_sentence() -> void:
	for type: String in Txt.event_types():
		assert_true(Txt.has_event(type), type)
	assert_false(Txt.has_event("brand_new_event"))


func test_symbol_details_by_kind() -> void:
	var card := CardDb.face("upg_44_wing")
	card["id"] = "g_c07"
	var cards := {"g_c07": card}
	var scrap := {"type": "symbol_used", "p": 0, "card": "g_c07", "kind": "scrap", "cards": [CardDb.face("speed_1"), CardDb.face("heat")], "reshuffled": true}
	var text := Txt.event_plain(scrap, NAMES, cards)
	assert_string_contains(text, "Aileron")
	assert_string_contains(text, "2 cartes de la pioche à la défausse")
	assert_string_contains(text, "remélangée")
	var asl := {"type": "symbol_used", "p": 1, "card": "g_c07", "kind": "adjust_limit", "limit_adjust": -1}
	assert_string_contains(Txt.event_plain(asl, NAMES, cards), "-1")
	var acc := {"type": "symbol_used", "p": 1, "card": "g_c07", "kind": "accelerate", "bonus": 3}
	assert_string_contains(Txt.event_plain(acc, NAMES, cards), "+3 Vitesse")
	assert_eq(Txt.caption(acc, NAMES), "Accélération +3")
	var plus := {"type": "symbol_used", "p": 0, "card": "g_c07", "kind": "plus", "results": [CardDb.face("speed_4")]}
	assert_string_contains(Txt.event_plain(plus, NAMES, cards), "retourne Vitesse 4")
	var lookup := func(id: String) -> Dictionary: return cards.get(id, {})
	assert_string_contains(Txt.event_plain({"type": "cost_paid", "p": 0, "card": "g_c07", "amount": 1}, NAMES, lookup), "Aileron")
	assert_string_contains(Txt.event_plain({"type": "cost_paid", "p": 0, "card": "zzz", "amount": 1}, NAMES), "une carte")


func test_captions() -> void:
	var corner := {"type": "corner", "p": 0, "corner_number": 2, "limit": 3, "speed": 6, "excess": 3, "heat_paid": 3, "ok": true}
	assert_eq(Txt.caption(corner, NAMES), "Virage 2 · Limite 3 · Vitesse 6 → −3 Chaleur")
	assert_eq(Txt.caption_tone(corner), &"heat")
	assert_eq(Txt.caption({"type": "spin_out", "p": 1}, NAMES), "Tête-à-queue !")
	assert_eq(Txt.caption_tone({"type": "spin_out"}), &"danger")
	assert_eq(Txt.caption({"type": "turn_started", "p": 1, "index": 0, "count": 3}, NAMES), "Tour de Max")
	assert_eq(Txt.caption({"type": "step", "p": 0, "step": "REACT", "status": "active"}, NAMES), "", "silent")
	assert_eq(Txt.caption({"type": "slipstream", "p": 0, "used": false}, NAMES), "")
	assert_eq(Txt.caption({"type": "slipstream", "p": 0, "used": true, "distance": 3}, NAMES), "Aspiration +3")
	for type: String in Txt.event_types():
		var c := Txt.caption({"type": type}, NAMES)
		assert_eq(c.find("{"), -1, type)


func test_step_skip_reasons_are_short() -> void:
	for reason in ["cluttered", "not_last", "nothing_to_do", "finished", "no_car_ahead", "would_cross_finish", "no_corner", "nothing_to_discard"]:
		var text := Txt.step_skip_reason("SLIPSTREAM", reason)
		assert_ne(text, "Sautée", reason)
		assert_lt(text.length(), 40, reason)
	assert_eq(Txt.step_skip_reason("CORNER", "no_corner"), "Aucun virage franchi")
	assert_eq(Txt.step_skip_reason("CORNER", "???"), "Sautée")


func test_ui_and_race_strings() -> void:
	assert_eq(Txt.UI.default_name(0), "Léa")
	assert_eq(Txt.UI.default_name(7), Txt.UI.default_name(1))
	assert_eq(Txt.UI.bot_level_name(SeatInfo.AGGRESSIVE), "Agressif")
	assert_eq(Txt.UI.laps_label(1), "1 tour")
	assert_eq(Txt.UI.laps_label(3), "3 tours")
	assert_eq(Txt.UI.resume_detail("Limoilou", 4, ["Léa", "Max"]), "Limoilou · Manche 4 · Léa, Max")
	assert_eq(Txt.UI.rank_label(1), "1er")
	assert_eq(Txt.Race.gear_summary(3, 3), "Rapport 3 → 3 cartes")
	assert_eq(Txt.Race.speed_range(9, 12), "Vitesse 9 à 12")
	assert_eq(Txt.Race.speed_range(9, 9), "Vitesse 9")
	assert_eq(Txt.Race.discard_button(0), "Garder ma main")
	assert_eq(Txt.Race.discard_button(2), "Défausser 2 cartes")
	assert_eq(Txt.Race.slipstream_button(2), "Prendre l'aspiration (+2)")
	assert_eq(Txt.Race.turn_subtitle(0, 4), "1er à jouer sur 4")
	assert_eq(Txt.Race.turn_subtitle(3, 4), "Dernier à jouer sur 4")
