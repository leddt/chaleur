extends "res://trailer/trailer_shot.gd"
## Framework demo: Limoilou, Léa vs 1 bot, round 2 (scenario plan_2p). Slow
## push-in on Léa's car while she plans through the real UI (gear, cards
## clicked one by one, « Valider »); plans and cards are revealed, and the
## camera pushes in on the first car that moves, tracks it, shakes on arrival.


func _init() -> void:
	duration = 10.5


func setup() -> void:
	await open_scenario("plan_2p")
	cam_lock()


func timeline() -> void:
	cam_car(0, 2.4, 3.5)
	await at(0.3)
	release_flow()  # the bot plans if it has not yet, then Léa is asked
	var cmd := decide(0)
	await plan(0, int(cmd["gear"]), cmd["cards"])
	var mv := await beat("move", -1, 10.0)
	if not mv.is_empty():
		cam_car(int(mv["p"]), 3.4, 1.2)
		await wait(1.5)
		cam_shake(6.0, 0.3)
