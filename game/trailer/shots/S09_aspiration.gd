extends "res://trailer/shots/_race_kit.gd"
## S09 « Colle-toi. Aspire. Dépasse. » (storyboard bars 19-20): Orsainville,
## 6 cars, round 2: Léa sits right behind a rival and is offered the
## slipstream (the +2 ghost car on the board, the Aspiration panel). On b3
## « Prendre l'aspiration (+2) » is clicked: her car slides 2 spaces with the
## slipstream trail. Board + the action panel only; camera behind the cars,
## whip-pan in. Storyboard b3 = the click.

const LEA := 0
const SEED := 2
const SLIP_COMMAND := 38


func _init() -> void:
	duration = sb_duration(8)


func setup() -> void:
	# Command 38 = Léa's slipstream choice (use: true in the fast-forward).
	await open_scenario(moment("orsainville", SEED, 1, 1, 6, SLIP_COMMAND))
	await wait_until(func() -> bool: return find_button("aspiration") != null, 10.0)
	board_only()
	reveal([&"action"], 0.0)
	cam_lock(true)
	cam_follow(LEA, 3.2, 0.0, Vector2(-260, 60))


func is_ready_to_roll() -> bool:
	return find_button("aspiration") != null


func timeline() -> void:
	cam_follow(LEA, 3.5, sb(3), Vector2(-200, 60))
	await at_sb(3)
	await click(find_button("aspiration"), 0.1)
	await wait(0.35)
	conceal([&"action"], 0.3)
	cam_follow(LEA, 3.3, 1.6, Vector2(-120, 60), Tween.TRANS_CUBIC, Tween.EASE_OUT)
