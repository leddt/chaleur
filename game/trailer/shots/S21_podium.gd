extends "res://trailer/trailer_shot.gd"
## S21 (bars 41-42, 8 beats, HIT 41.1): the podium of S20's race (Limoilou,
## 1 lap, 6 cars, seed 42: Léa wins on the racing line beside Inès; every
## move is BotDriver's legal choice, see trailer/tools/finish_search.gd).
## The results screen's podium reveal is replayed in the footage: the blocks
## start rising on b1 (the HIT), 3rd and 2nd land, the winner lands on b5
## (confetti, « Léa » igniting). The lens holds the whole results screen
## (both cards complete) while the blocks rise; as she lands, the statistics
## card fades out, the podium card slides to the centre and the lens punches
## in to ~1.8x on it (« VICTOIRE · Léa l'emporte ! » to the blocks in frame,
## nothing cut by an edge). Presentation only: no game state is touched.
## 1 s handle before b1, ~1.5 s after b8.

const Lens := preload("res://trailer/shots/_strategy_lens.gd")
const BEAT := 60.0 / 144.0
const HANDLE := 1.0
## Footage time from podium.play() to the winner's landing (3 rises + fades).
const RISE := 1.97
## Final lens zoom: title to the block numbers in frame.
const ZOOM := 1.8

var lens: Node


func _init() -> void:
	bpm = 144.0
	duration = HANDLE + 8.0 * BEAT + 1.5


func setup() -> void:
	var s := Scenario.new()
	s.setup("trailer_S21", "S20's race, finished", "limoilou", 42, 1)
	s.with_seats(1, 6)
	s.until = Cond.finished()
	await open_scenario(s)
	await wait_until(func() -> bool: return _podium() != null, 10.0)
	await wait(4.6)  # the screen's own reveal and confetti are over
	lens = Lens.attach(self)
	lens.set_view(Vector2(640, 360), 1.0)


func _podium() -> Control:
	var s := screen()
	return s.get(&"podium") as Control if s != null and &"podium" in s else null


func _flame_point() -> Vector2:
	var flame: Variant = _podium().call(&"winner_flame")
	return Lens.center_of(flame as Control) if flame is Control else Vector2(430, 400)


func timeline() -> void:
	var podium := _podium()
	var screen_node := screen()
	var stats: Control = screen_node.get(&"stats_table")
	var card := stats.get_parent().get_child(0) as Control
	var shift := 150.0
	var r := card.get_global_rect()
	# Top of the frame just above the card's « VICTOIRE » eyebrow at ZOOM.
	var centre := Vector2(r.get_center().x + shift, r.position.y + 2.0 + 360.0 / ZOOM)
	await at(HANDLE + 4.0 * BEAT - RISE)
	podium.call(&"play")  # blocks flat, then 3rd, 2nd, winner: confetti + flames on b5
	await at(HANDLE + 3.0 * BEAT)
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(stats, ^"modulate:a", 0.0, 0.45)
	tw.tween_property(card, ^"position:x", card.position.x + shift, 0.75)
	lens.move(centre, ZOOM - 0.08, 0.75, Tween.TRANS_CUBIC, Tween.EASE_IN_OUT)
	await at(HANDLE + 3.0 * BEAT + 0.8)
	lens.move(centre, ZOOM, duration - now(), Tween.TRANS_LINEAR)
