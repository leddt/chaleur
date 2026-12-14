extends "res://trailer/shots/_race_kit.gd"
## S07 « Trop vite au virage ? » (storyboard bars 15-16): Limoilou, 2 cars.
## Max (bot) takes the hairpin (corner 4, limit 2) at Speed 6: he pays 4
## Heat, the corner badge pops. Board only, camera tight on the corner, the
## car runs through it, slow push-in. Storyboard b1 = the car crosses the
## corner line, b3 = the badge.

const MAX := 1
const CORNER_NUMBER := 4
var _corner := Vector2.ZERO


func _init() -> void:
	duration = sb_duration(8)


func setup() -> void:
	# Command 49 = Max's last plan of round 8: his reveal moves him 55 -> 61.
	await open_scenario(moment("limoilou", 5, 1, 1, 2, 49, Policies.reckless()))
	hold_before("move", MAX)
	hold_before("corner", MAX)
	hold_before("turn_started", 0)  # nothing after the badge (Léa's turn banner)
	await play_live()
	await held_at()
	var model := board().track() as TrackModel
	for c in model.corners():
		if c.number == CORNER_NUMBER:
			_corner = corner_point(c.id)
	board_only()
	cam_lock(true)
	var at := car_progress(MAX)
	cam_rect(rect_around([_corner, track_point(at - 1), track_point(at + 6)], 40.0), 0.0)


func timeline() -> void:
	cam_push(1.12, sb(3))
	await at(0.6)
	cue()  # the car crosses the corner line around b1
	await frames(2)
	pace(5.0)  # the bot's quick React / Slipstream steps (the move keeps its speed)
	await held_at()
	await at_sb(3)
	pace(1.0)
	cue()  # the corner badge pops on b3
	cam_to(_corner.lerp(car_point(MAX), 0.4), cam().zoom / cam().fit_zoom() * 1.25, 0.5, Tween.TRANS_CUBIC, Tween.EASE_OUT)
	await wait(0.3)
	cam_shake(6.0, 0.3)
	await wait(0.6)
	cam_drift(Vector2(-6, 0), 0.03)
