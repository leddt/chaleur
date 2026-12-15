extends "res://trailer/trailer_shot.gd"
## S03 (bars 5-6, 8 beats): « Puis… tout se révèle. » Two cars, round 2
## (scenario reveal_2p, live): Léa's plan goes in, plans are revealed and the
## camera sits close on the « Cartes jouées » strip while Max's cards flip one
## by one, his VITESSE total lands, then pulls back as his car runs.
## The director's timing is not beat-synced: the log prints each beat's
## footage time (« Trailer S03 beat … ») so the edit can place the flips.

const Lens := preload("res://trailer/shots/_strategy_lens.gd")

var lens: Node


func _init() -> void:
	bpm = 144.0
	duration = 6.6


func setup() -> void:
	await open_scenario("reveal_2p")
	lens = Lens.attach(self)
	race().director.beat_started.connect(func(ev: Dictionary) -> void:
		print("Trailer S03 beat %.3f %s p=%s" % [now(), ev.get("type", ""), ev.get("p", "")]))
	race().hud.strip.visibility_changed.connect(func() -> void:
		print("Trailer S03 strip visible=%s at %.3f" % [race().hud.strip.visible, now()]))
	lens.set_view(_strip_center() - Vector2(0, 10), 1.5)


func _strip_center() -> Vector2:
	return Vector2(487, 430)


func timeline() -> void:
	lens.move(_strip_center() - Vector2(0, 4), 1.6, 1.8)
	await play_live()
	# Footage ≈ 2.1 s: Max's cards flip (cascade), 3.0 / 3.5 s: his Stress
	# cards resolve, 4.0 s: VITESSE total, 4.2 s: his car starts to run.
	await at(1.8)
	lens.move(_strip_center() + Vector2(0, 6), 1.75, 0.6)
	await at(2.15)  # the cards are in: centre on the strip as it is now
	var strip: Control = race().hud.strip
	lens.move(Lens.center_of(strip) + Vector2(0, 6), 1.95, 1.85, Tween.TRANS_QUAD, Tween.EASE_OUT)
	await at(4.1)
	lens.move(Vector2(600, 340), 1.32, 1.6)
