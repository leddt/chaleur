extends "res://trailer/trailer_shot.gd"
## S15 (bars 30-31, 8 beats): the track editor on a new track, all real
## mouse input. b1-b3: three control points are dragged and the road
## reshapes live (a hairpin dent, two bulges); b4 « Cases » mode, a space of
## the dent is picked; b5 « Ajouter un virage » (the corner panel opens,
## the check turns green); b7 the limit spinner goes 3 → 2. Gentle push-in
## 1.0 → 1.02 from b4 (only the screen margins leave the frame). 1 s handles: the action runs t = 1.0 .. 4.333.

const Fx := preload("res://trailer/features/features_fx.gd")
const In := preload("res://trailer/features/features_input.gd")
const HANDLE := 1.0
## [point index, target (canvas px, unscaled screen), path bow] per beat.
const DRAGS := [[2, Vector2(470, 410), Vector2(-24, 0)], [1, Vector2(870, 500), Vector2(20, -10)],
		[3, Vector2(70, 500), Vector2(-20, -10)]]

var e: Node


func _init() -> void:
	duration = HANDLE + 8 * 60.0 / 144.0 + HANDLE
	bpm = 144.0


func setup() -> void:
	await go(&"track_editor", {"new": true})
	e = screen()
	await wait(0.8)
	e.inspector.inspectors[1].limit.value = 3


func timeline() -> void:
	for i in DRAGS.size():
		await at(HANDLE + beat_seconds(i) - 0.03)
		var d: Array = DRAGS[i]
		await In.drag(self, _pt(int(d[0])), d[1], 0.3, d[2])
	await at(HANDLE + beat_seconds(3) - 0.04)
	Fx.ui_push(e, 1.0, 1.02, duration - now(), Vector2(0.75, 0.5))
	await click(find_button(Txt.Editor.MODES[1], e), 0.06)
	await at(HANDLE + beat_seconds(3.5))
	await click_at(_pt(2))
	await at(HANDLE + beat_seconds(4) - 0.04)
	await click(find_button(Txt.Editor.ADD_CORNER, e), 0.06)
	await at(HANDLE + beat_seconds(6) - 0.04)
	var spin: SpinBox = e.inspector.inspectors[1].limit
	var r := spin.get_global_rect()
	await click_at(Vector2(r.end.x - 4.0 * e.scale.x, r.get_center().y + r.size.y * 0.25))
	if int(spin.value) != 2:
		spin.value = 2
	hover_at(Vector2(-4000, -4000))


## Real click at canvas position [param pos].
func click_at(pos: Vector2) -> void:
	hover_at(pos)
	await frames(1)
	_mouse_button(pos, true)
	await wait(0.06)
	_mouse_button(pos, false)


## Canvas position of control point [param i].
func _pt(i: int) -> Vector2:
	var b: Control = e.board
	return b.get_global_transform() * b.world_to_screen(e.ed.doc.spline.get_point(i).position)
