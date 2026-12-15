extends "res://trailer/shots/_race_kit.gd"
## S08 tête-à-queue (storyboard bars 17-18): Limoilou, reckless Léa (the
## spin_out scenario's race, round 6) runs 15 spaces past corner 3 (limit 3):
## the corner badge turns red, she spins out 8 spaces back, the game's
## « Tête-à-queue ! » banner, then her 2 Stress cards fly into her hand.
## Board only (the cockpit fades in for the Stress cards); camera on the car
## and the red badge, then tight on the spinning car (drawn above the
## banner), pulling back. Storyboard b1 = the spin starts.

const LEA := 0
const CORNER_NUMBER := 3


func _init() -> void:
	duration = sb_duration(8)


func setup() -> void:
	# Command 40 = the bot's discard: Léa's turn (reveal, 41 -> 56).
	await open_scenario(moment("limoilou", 3, 1, 1, 2, 40, Policies.reckless()))
	hold_before("corner", LEA)
	hold_before("spin_out", LEA)
	autopilot(true, 0.1)  # her React: the same BotDriver choices as the fast-forward
	await play_live()
	await held_at()
	board_only()
	cam_lock(true)
	var sign := Vector2.ZERO
	for c in (board().track() as TrackModel).corners():
		if c.number == CORNER_NUMBER:
			sign = corner_point(c.id)
	cam_rect(rect_around([sign, car_point(LEA)], 50.0), 0.0)
	cue()  # the corner badge turns red (pre-roll: it is up at frame 0)
	await held_at()


func timeline() -> void:
	cam_push(1.08, 1.0)
	await at_sb(1)
	cue()  # b1: the spin, the banner
	cam_follow(LEA, 3.6, 0.7, Vector2(0, -150), Tween.TRANS_CUBIC, Tween.EASE_OUT)
	cam_shake(12.0, 0.5)
	await at_sb(2.8)
	cam_follow(LEA, 3.0, 2.0, Vector2(0, -120))
	await at_sb(4.6)
	reveal([&"cockpit"], 0.35)  # her hand, for the Stress cards
