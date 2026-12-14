extends "res://trailer/trailer_shot.gd"
## S04 (bars 7-10, 16 beats): the title. Blurred, darkened Limoilou board
## drifting under « CHALEUR » in flames (slam lands on the DROP), then the
## chrome tagline slides in on bar 9. 1 s handles on both sides:
## t = 1.0 is the impact (bar 7.1), t = 4.333 the tagline (bar 9.1),
## the out point is t = 7.667 (end of bar 10).

const Fx := preload("res://trailer/features/features_fx.gd")
const T := preload("res://trailer/features/features_text.gd")
const HANDLE := 1.0
const SLAM := 0.25

var _title: TitleCard
var _tag: TitleCard


func _init() -> void:
	duration = HANDLE + 16 * 60.0 / 144.0 + HANDLE
	bpm = 144.0


func setup() -> void:
	Fx.board(screen(), "limoilou", [[6, 0], [5, 1], [4, 0], [3, 1], [2, 0], [1, 1]])
	cam_lock(true)
	cam_to(track_point(4.0), 2.3, 0.0)
	Fx.blur_veil(overlay(), 8.0, 0.38, 0.85)
	_title = add_card({"text": T.TITLE, "style": "flame", "size": 185, "flames": 1.1, "kerb": true,
			"y": 0.44, "bg": "none", "intro": "slam", "intro_seconds": SLAM, "ignite": 0.7})
	_tag = add_card({"text": T.TAGLINE, "style": "chrome", "size": 50, "kerb": false,
			"y": 0.70, "bg": "none", "intro": "fade", "intro_seconds": 0.12})


func timeline() -> void:
	cam_drift(Vector2(14.0, -4.0), 0.012)
	Fx.ui_push(_title, 1.0, 1.04, duration)
	Fx.ui_push(_tag, 1.0, 1.04, duration)
	await at(HANDLE - SLAM)
	_title.play_in()
	await at(HANDLE + beat_seconds(8) - 0.05)
	_slide_in(_tag)


## The tagline slides in from the right with a short overshoot.
func _slide_in(card: TitleCard) -> void:
	var box: Control = card.get(&"_box")
	var home := box.position
	box.position = home + Vector2(260, 0)
	card.play_in()
	box.create_tween().tween_property(box, ^"position", home, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
