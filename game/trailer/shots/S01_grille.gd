extends "res://trailer/shots/_race_kit.gd"
## S01 grid (storyboard bars 1-2): a fresh race on Orsainville, 6 cars (Léa +
## 5 bots) on the starting grid. Board only, tight on the grid with a slow
## push-in; the game's « Départ ! » banner (race_started beat, held until
## then) lands on b5 (the edit adds a zoom punch on it). Faster push-in
## (1.4x over the shot). The edit fades in from black over b1-b2.

const Director := preload("res://presentation/race/director.gd")


func _init() -> void:
	duration = sb_duration(8)


func setup() -> void:
	# The race screen plays race_started as soon as it opens: freeze its
	# director the moment it is created, so the start waits for b5.
	var freeze := func(n: Node) -> void:
		if n.get_script() == Director:
			n.set(&"held", true)
	get_tree().node_added.connect(freeze)
	await start_race({"track": "orsainville", "seats": 6, "humans": 1, "seed": 7}, true)
	get_tree().node_added.disconnect(freeze)
	hold_before("race_started")
	hold_before("round_started")  # « Manche 1 » would follow in the handle
	board_only()
	cam_lock(true)
	await frames(2)
	# Grid high and right of centre: the banner crosses the middle of the
	# screen and the caption sits in the lower-left third.
	var r := _grid_rect()
	var z := cam().zoom_for(r) * 0.92
	cam().move(r.get_center() - Vector2(100, -140) / z, z, 0.0)


func is_ready_to_roll() -> bool:
	return is_held()


func _grid_rect() -> Rect2:
	var pts: Array = []
	for p in Session.seats.size():
		pts.append(car_point(p))
	return rect_around(pts, 70.0)


func timeline() -> void:
	cam_push(1.4, duration, Tween.TRANS_LINEAR)
	await at(sb(5) - 0.08)
	cue()  # « Départ ! »
