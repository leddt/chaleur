extends "res://trailer/shots/_race_kit.gd"
## S20 « Au fil d'arrivée ! » (storyboard bars 39-40): Limoilou, 1 lap, 6
## cars, seed 42, round 8 (found by trailer/tools/finish_search.gd: every
## move is BotDriver's legal choice). Léa launches on b1 (58 → 72), crosses
## the line (confetti, « Léa à l'arrivée ! »), then Inès pulls up on the
## SAME space beside her (57 → 72, b5): Léa holds the racing line and wins
## (S21 shows this race's podium). Board only; the camera rides with Léa,
## then settles on the two cars side by side.

const LEA := 0
const INES := 4
const SEED := 42
const LAST_PLAN := 184 ## Command 184 = the last plan of round 8 (finish_search: index 183).


func _init() -> void:
	duration = sb_duration(8)


func setup() -> void:
	await open_scenario(moment("limoilou", SEED, 1, 1, 6, LAST_PLAN))
	hold_before("move", LEA)
	hold_before("move", INES)
	hold_before("finish_crossed", INES)  # her own banner would cover Léa's
	autopilot(true, 0.3)
	board_only()
	pace(0.0)  # reveal + Hugo's turn: done in the pre-roll
	await play_live()
	await held_at()
	print("Trailer S20 Léa %d Inès %d" % [car_progress(LEA), car_progress(INES)])
	cam_lock(true)
	cam_follow(LEA, 3.6, 0.0, Vector2(-260, 40))


func timeline() -> void:
	await at(0.2)  # in the handle: she is already flying on b1
	pace_by_beat({"move": 1.8, "finish_crossed": 2.0}, 0.0)
	cue()  # Léa
	await wait_until(func() -> bool: return past_finish_line(LEA), 5.0)
	print("Trailer S20 Léa crosses at %.3f" % now())
	cam_shake(8.0, 0.35)
	await held_at()
	print("Trailer S20 Inès held at %.3f" % now())
	var lea := car_point(LEA)
	var r := rect_around([lea, finish_line_point()], 70.0)
	cam().move(finish_line_point().lerp(lea, 0.62), cam().zoom_for(r) * 1.05, 0.5, false,
			Tween.TRANS_CUBIC, Tween.EASE_OUT)
	pace_by_beat({"move": 2.4, "slipstream": 2.4}, 0.0)
	cue()  # Inès
	await wait_until(func() -> bool: return shown_progress(INES) >= 71.3, 5.0)
	print("Trailer S20 Inès lands at %.3f" % now())
	# Side by side: snap in on the two cars.
	cam_follow(LEA, cam().zoom / cam().fit_zoom() * 1.6, 0.3, Vector2(50, 0), Tween.TRANS_CUBIC, Tween.EASE_OUT)
	cam_shake(6.0, 0.3)
