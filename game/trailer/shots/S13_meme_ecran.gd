extends "res://trailer/trailer_shot.gd"
## S13 (bar 27, 4 beats): hot-seat. The real « pass the device » card
## (scenario hotseat_handoff: Léa + Max on one screen + 1 bot, round 2);
## the card holds b1-b2 (readable), on b3 « Je suis Léa — afficher ma
## main » is clicked for real and her hand comes up. 1 s handles: the action
## runs t = 1.0 .. 2.667 (click at t = 1.833).

const Fx := preload("res://trailer/features/features_fx.gd")
const HANDLE := 1.0

var _button: BaseButton


func _init() -> void:
	duration = HANDLE + 4 * 60.0 / 144.0 + HANDLE
	bpm = 144.0


func setup() -> void:
	await open_scenario("hotseat_handoff")
	release_flow()
	await wait_until(func() -> bool:
		_button = find_button("afficher ma main", get_tree().root)
		return _button != null, 15.0)
	await wait(0.6)


func is_ready_to_roll() -> bool:
	return _button != null


func timeline() -> void:
	var s := screen() as Control
	var tw := Fx.ui_push(s, 1.3, 1.42, HANDLE + beat_seconds(2))
	await at(HANDLE + beat_seconds(2) - 0.06)
	await click(_button, 0.06)
	hover_at(Vector2(-4000, -4000))
	tw.kill()
	# Hard cut to the hand: the whole race screen, then a slow push on the hand.
	Fx.ui_push(s, 1.0, 1.06, duration - now(), Vector2(0.45, 0.95))
