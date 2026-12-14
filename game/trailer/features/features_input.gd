extends RefCounted
## Trailer « features » shots: real mouse drags (pushed press / motion /
## release events, so the editor's own gesture code runs). Debug only.


## Drags the (invisible) mouse from [param from] to [param to] (canvas px)
## over [param seconds], easing in and out; [param bend] bows the path.
static func drag(shot: Node, from: Vector2, to: Vector2, seconds: float, bend: Vector2 = Vector2.ZERO) -> void:
	var vp := shot.get_viewport()
	_motion(vp, from, 0)
	await shot.frames(1)
	_button(vp, from, true)
	await shot.frames(1)
	var n := maxi(2, roundi(seconds * 60.0))
	var last := from
	for i in range(1, n + 1):
		var t := float(i) / n
		var e := t * t * (3.0 - 2.0 * t)
		var p := from.lerp(to, e) + bend * sin(PI * e)
		_motion(vp, p, MOUSE_BUTTON_MASK_LEFT, p - last)
		last = p
		await shot.frames(1)
	_button(vp, to, false)


static func _motion(vp: Viewport, pos: Vector2, mask: int, rel: Vector2 = Vector2.ZERO) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	ev.relative = rel
	ev.button_mask = mask
	vp.push_input(ev, true)


static func _button(vp: Viewport, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	vp.push_input(ev, true)
