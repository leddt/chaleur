extends "res://trailer/shots/_race_kit.gd"
## S19 final lap (storyboard bars 37-38): Limoilou, 2 laps, 3 cars, round 9.
## Léa leads: her 13-space reveal move carries her over the start / finish
## line (b1) onto the last lap; the game's « Dernier tour ! » banner follows
## (b2-b3; its stinger is muted with the game music, the trailer cue hits).
## Board only; camera tight on the checkers, the car crosses the frame.
## b4-b8: the banner gone, the camera pulls back over the line and the two
## chasers storm through after her (their real moves, fast, no banners).

const LEA := 0
const SEED := 1
const MOVE_COMMAND := 98
const CROSS_DELAY := 0.917 ## Seconds from the move's start to the line (measured, pace 1.6).


func _init() -> void:
	duration = sb_duration(8)


func setup() -> void:
	# Command 98 = the command whose events include Léa's 59 -> 72 reveal move.
	await open_scenario(moment("limoilou", SEED, 2, 1, 3, MOVE_COMMAND))
	hold_before("move", LEA)
	hold_before("lap", LEA)
	autopilot(true, 0.3)
	board_only()
	await play_live()
	await held_at()
	cam_lock(true)
	cam_to(finish_line_point(), 4.0, 0.0)


func timeline() -> void:
	cam_drift(Vector2(6, 0), 0.02)
	await at(sb(1) - CROSS_DELAY)
	pace(1.6)  # a faster run
	cue()  # the run: over the checkers on b1
	await wait_until(func() -> bool: return past_finish_line(LEA), 5.0)
	cam_shake(6.0, 0.3)
	# Then ride along: the car stays above the banner, the line behind it.
	cam_follow(LEA, 4.4, 0.9, Vector2(60, -150), Tween.TRANS_CUBIC, Tween.EASE_OUT)
	await held_at()
	pace_by_beat({"lap": 1.0, "move": 1.9}, 0.0)
	_pilot_pace = 0.05  # Léa's own end-of-turn steps go by at once
	cue()  # « Dernier tour ! »
	print("Trailer S19 lap at %.3f, cars %d %d %d" % [now(), car_progress(0), car_progress(1), car_progress(2)])
	await at(sb(3.6))
	show_hud(false)  # no turn banners for the chasers
	var pts: Array = [car_point(LEA), finish_line_point()]
	for p in [1, 2]:
		if absf(shown_progress(p) - shown_progress(LEA)) < 14.0:
			pts.append(car_point(p))
	cam_rect(rect_around(pts, 90.0), 0.7, Tween.TRANS_CUBIC, Tween.EASE_IN_OUT)
	await wait(0.7)
	cam_drift(Vector2(-10, 0), 0.05)
