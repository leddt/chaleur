extends GutTest
## QA playtest (solo vs bots): a "+" symbol emits `flip` (cause plus) then
## `symbol_used` (kind plus, same card in `results`). The "Cartes jouées"
## strip must show the flipped card once (seen twice in play: Speed 8 shown
## as 3, 4, 4RM, 1, 1 with the total "3 + 4 + 1").

const Director := preload("res://presentation/race/director.gd")
const RaceBeats := preload("res://presentation/race/race_beats.gd")
const RaceHud := preload("res://presentation/race/race_hud.gd")


class Ctx:
	extends RefCounted

	func cockpit_player() -> int:
		return 0

	func hand_visible() -> bool:
		return true

	func shot(_key: String) -> void:
		pass


var hud: RaceHud
var director: Director
var beats: RaceBeats


func before_each() -> void:
	hud = RaceHud.new()
	add_child_autofree(hud)
	hud.board.set_track(TrackLibrary.load("limoilou"))
	hud.board.add_car(0, Palette.player_color(0), 1)
	hud.board.place_cars({0: {"progress": 5, "spot": 0}})
	director = Director.new()
	director.pace = 0.0
	add_child_autofree(director)
	beats = RaceBeats.new()
	var names: Array[String] = ["Inès"]
	var colors: Array[Color] = [Palette.player_color(0)]
	beats.setup(hud, director, Ctx.new(), names, colors)
	director.beats = beats
	hud.standings.setup(names, colors, [&"human"])
	beats.vm.load_snapshot({"players": [{"gear": 3, "engine": 5, "lap": 1, "hand_count": 4, "deck_count": 10,
		"discard_count": 0, "progress": 5, "spot": 0}], "round": 1, "phase": "RESOLVE", "config": {"laps": 2}})


func test_plus_flip_card_shown_once() -> void:
	var upg := {"id": "g_c93", "def": "upg_47_4wd", "kind": "upgrade", "speed": -1, "speeds": [],
		"symbols": [{"kind": "plus", "amount": 1}, {"kind": "accelerate", "amount": 1}], "title": "upg_47_4wd"}
	var s3 := {"id": "p0_c01", "def": "speed_3", "kind": "speed", "speed": 3, "speeds": [3], "symbols": [], "title": "speed_3"}
	var res := {"id": "p0_c08", "def": "speed_1", "kind": "speed", "speed": 1, "speeds": [1], "symbols": [], "title": "speed_1"}
	director.enqueue([
		{"type": "turn_started", "p": 0, "index": 0, "count": 1},
		{"type": "cards_revealed", "p": 0, "cards": [s3, upg]},
		{"type": "flip", "p": 0, "cause": "plus", "source": "g_c93", "discarded": [], "result": res, "reshuffled": false},
		{"type": "symbol_used", "p": 0, "card": "g_c93", "symbol": 0, "kind": "plus", "amount": 1, "results": [res]},
	])
	await wait_until(func() -> bool: return not director.is_busy(), 5.0)
	# card_ids() is keyed by id and hides duplicates: count the card views.
	var row: Node = hud.strip.get("_cards")
	var shown: Array[String] = []
	for c in row.get_children():
		if c is CardView and not c.is_queued_for_deletion():
			shown.append((c as CardView).card_id())
	assert_eq(shown.count("p0_c08"), 1, "flipped card shown once in the strip, got %s" % [shown])
	assert_eq(shown.size(), 3, "3 cards in play (speed_3, upgrade, flipped speed_1), got %s" % [shown])
