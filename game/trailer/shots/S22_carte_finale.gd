extends "res://trailer/trailer_shot.gd"
## S22 (bars 43-48, 24 beats): the end card. Same blurred board as S04;
## « CHALEUR » punches in and ignites (43.1), chrome tagline (44.1), the
## feature line and the unofficial-adaptation notice (45.1), a flare + shake
## on the button (47.1), fade to black over bar 48. 1 s handles: the card
## runs from t = 1.0 to t = 11.0; t = 11.0..12.0 is black.

const Fx := preload("res://trailer/features/features_fx.gd")
const T := preload("res://trailer/features/features_text.gd")
const HANDLE := 1.0
const PUNCH := 0.3

var _title: TitleCard
var _tag: TitleCard
var _features: TitleCard
var _notice: TitleCard


func _init() -> void:
	duration = HANDLE + 24 * 60.0 / 144.0 + HANDLE
	bpm = 144.0


func setup() -> void:
	Fx.board(screen(), "orsainville", [[9, 0], [8, 1], [7, 0], [6, 1], [5, 0], [4, 1]])
	cam_lock(true)
	cam_to(track_point(7.0), 1.6, 0.0)
	Fx.blur_veil(overlay(), 8.0, 0.42, 0.85)
	_title = add_card({"text": T.TITLE, "style": "flame", "size": 180, "flames": 1.1, "kerb": true,
			"y": 0.40, "bg": "none", "intro": "punch", "intro_seconds": PUNCH, "ignite": 1.2})
	_tag = add_card({"text": T.TAGLINE, "style": "chrome", "size": 50, "kerb": false,
			"y": 0.645, "bg": "none", "intro": "fade", "intro_seconds": 0.15})
	_features = add_card({"text": T.FEATURES, "style": "plain", "size": 30, "kerb": false,
			"y": 0.77, "bg": "none", "intro": "fade", "intro_seconds": 0.3})
	_notice = add_card({"text": Txt.UI.MENU_FOOTER, "style": "plain", "size": 15, "kerb": false,
			"y": 0.945, "bg": "none", "intro": "fade", "intro_seconds": 0.6})
	(_notice.title as Label).add_theme_color_override(&"font_color", Look.TEXT_MUTED)


func timeline() -> void:
	cam_drift(Vector2(-10.0, 3.0), 0.01)
	for c: TitleCard in [_title, _tag, _features]:
		Fx.ui_push(c, 1.0, 1.035, duration)
	await at(HANDLE - PUNCH * 0.5)
	_title.play_in()
	await at(HANDLE + beat_seconds(4) - 0.05)
	_rise(_tag)
	await at(HANDLE + beat_seconds(8))
	_rise(_features)
	_notice.play_in()
	await at(HANDLE + beat_seconds(16))
	_flare()
	await at(HANDLE + beat_seconds(20))
	await fade(0.0, 1.0, beat_seconds(4))


## Fades in while rising a few pixels.
func _rise(card: TitleCard) -> void:
	var box: Control = card.get(&"_box")
	var home := box.position
	box.position = home + Vector2(0, 28)
	card.play_in()
	box.create_tween().tween_property(box, ^"position", home, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## The button hit: the flames leap, a warm flash, a short shake.
func _flare() -> void:
	var flame := _title.title as KitFlameText
	var base := float(flame.material_flame.get_shader_parameter(&"flame_len"))
	var tw := flame.create_tween()
	tw.tween_property(flame.material_flame, ^"shader_parameter/flame_len", base * 1.45, 0.08)
	tw.tween_property(flame.material_flame, ^"shader_parameter/flame_len", base, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_title.call(&"_impact")
	cam_shake(10.0, 0.4)
