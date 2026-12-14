extends "res://trailer/trailer_shot.gd"
## S06 (bars 13-14, 8 beats): « Boost ? Ça va chauffer. » Orsainville, six
## cars, round 5 (scenario six_cars_midrace): Léa's React step. Framed on the
## MOTEUR gauge, the played strip and the React panel (push-in 1.19 → 1.22): b2 « Booster » is
## clicked (1 Heat leaves the engine, a card flips onto the strip, her speed
## jumps), her car runs (b5-b8) into corner 3, too fast: in the tail handle
## « Terminer la réaction » is clicked and she spins out (≈ 4.6 s, banner).
## 1 s handle before b1: shot b1 = footage 1.0 s.

const Lens := preload("res://trailer/shots/_strategy_lens.gd")
const HANDLE := 1.0
const BEAT := 60.0 / 144.0

var lens: Node


func _init() -> void:
	bpm = 144.0
	duration = HANDLE + 8.0 * BEAT + HANDLE + 1.7


func b(n: float) -> float:
	return HANDLE + (n - 1.0) * BEAT


func setup() -> void:
	await open_scenario("six_cars_midrace")
	lens = Lens.attach(self)
	race().director.beat_started.connect(func(ev: Dictionary) -> void:
		print("Trailer S06 beat %.3f %s p=%s" % [now(), ev.get("type", ""), ev.get("p", "")]))
	await wait_until(func() -> bool: return find_button("Booster") != null, 10.0)
	# MOTEUR gauge + played strip + React panel; the seat list (standings) is
	# faded out for this shot (presentation only) so no clipped tabs show, and
	# the frame's left edge falls in the gap between the shifter and the gauge.
	race().hud.standings.modulate.a = 0.0
	lens.set_view(Vector2(726, 418), 1.194)


func timeline() -> void:
	lens.move(Vector2(715, 425), 1.22, b(4))
	var boost := find_button("Booster")
	await at(b(2) - 0.10)
	await click(boost, 0.12)
	release_flow()  # the turn goes on after the React step (corner check, discard…)
	# Heat paid ≈ 1.45 s; the boost card flips onto the strip ≈ 2.2 s, the
	# total lands ≈ 2.65 s and she runs from ≈ 2.87 s (the React panel steps aside).
	await at(b(4) + 0.05)
	cam_lock()
	cam_car(0, 2.8, 1.2, 30.0)
	# Board area above the strip, top bar just out of frame (free area centre ≈ 763, 201).
	lens.move(Vector2(cam().view_rect().get_center().x - 60.0, 318.0), 1.4, 1.4)
	# React reopens once she has run (≈ 3.9 s): end it, the turn goes on.
	await wait_until(func() -> bool:
		var pb := race().hud.action.primary_button()
		return race().resolve.current_mode == "react" and pb != null and pb.is_visible_in_tree(), 4.0)
	await wait(0.15)
	await click(race().hud.action.primary_button(), 0.12)
