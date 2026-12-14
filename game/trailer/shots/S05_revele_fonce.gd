extends "res://trailer/shots/_race_kit.gd"
## S05 « Révèle. Fonce. » (storyboard bars 11-12): Orsainville, 6 cars,
## round 5. The last plan comes in, plans are revealed and Inès (bot) leads
## the turn: her 3 cards flip one per beat in the « Cartes jouées » strip
## (b1-b3), VITESSE 10 (b4), and her car runs 10 spaces (b5-b8). Board + the « Cartes jouées »
## strip only (the rest of the HUD hidden); the camera follows her car.

const INES := 4
const SEED := 1
const LAST_PLAN := 103


func _init() -> void:
	duration = sb_duration(8)


func setup() -> void:
	# Command 103 = Noah's plan, the last one: plans revealed, Inès plays first.
	await open_scenario(moment("orsainville", SEED, 1, 1, 6, LAST_PLAN))
	hold_before("cards_revealed", INES)
	hold_before("speed_total", INES)
	hold_before("move", INES)
	await play_live()
	await held_at()
	board_only()
	reveal([&"strip"], 0.0)
	cam_lock(true)
	cam_follow(INES, 2.8, 0.0, Vector2(200, -170))


func timeline() -> void:
	cam_follow(INES, 3.1, sb(5), Vector2(160, -170))
	await at(sb(1) - 0.05)
	pace(0.384)  # the strip flips one card every 0.42 s = one per beat
	cue()
	await held_at()
	pace(1.0)
	await at_sb(4)
	cue()  # VITESSE total
	await held_at()
	await at_sb(5)
	cue()  # the run
	cam_follow(INES, 2.7, 1.0, Vector2(80, -170))
