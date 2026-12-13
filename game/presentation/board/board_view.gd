class_name BoardView
extends "res://presentation/board/board_stage.gd"

## Reusable race board: the stage (board_stage.gd: track layers, cars,
## animations, overlays) plus a fit / follow / span camera that respects UI
## insets, and mouse pan / zoom. See README.md in this folder for the API.

## The user panned/zoomed by hand (true) or the view returned to automatic.
signal view_changed(user_override: bool)

const ZOOM_STEP := 1.15
const FOLLOW_LEAD := 26.0
const CAMERA_MOVE_SECONDS := 0.75

var _follow := -1
var _span := Rect2() ## World rect framed by frame_span (empty: none).
var _user_override := false
var _dragging := false


# --- Camera ------------------------------------------------------------------

## Follows `player` (closer zoom); returns when the camera has arrived.
func focus_car(player: int) -> void:
	follow_car(player)
	await _await_camera()


## Starts following `player` without waiting (-1 stops following).
func follow_car(player: int) -> void:
	_follow = player if _tokens.has(player) else -1
	_span = Rect2()
	_set_override(false)
	_camera.target_zoom = _camera.follow_zoom() if _follow >= 0 else _camera.fit_zoom


## Frames [param player]'s car and the track up to [param to_progress]
## (e.g. the reach of its maximum Speed) at a readable zoom; does not wait.
func frame_span(player: int, to_progress: float) -> void:
	var token: CarToken = _tokens.get(player)
	if token == null or _model == null:
		return
	_follow = -1
	_set_override(false)
	var box := Rect2(token.position, Vector2.ZERO)
	var steps := clampi(int(ceil(absf(to_progress - token.progress))), 1, 40)
	for i in steps + 1:
		box = box.expand(_model.pose(lerpf(token.progress, to_progress, float(i) / float(steps)), 0.5).origin)
	_span = box.grow(BoardStyle.CAR_LENGTH * 1.5)
	_camera.target_center = _span.get_center()
	_camera.target_zoom = _camera.zoom_for(_span)


## Frames the whole track; returns when the camera has arrived.
func fit_all() -> void:
	_follow = -1
	_span = Rect2()
	_set_override(false)
	_camera.target_center = _camera.fit_center
	_camera.target_zoom = _camera.fit_zoom
	await _await_camera()


## Back to the automatic view after manual pan/zoom.
func recenter() -> void:
	if _follow >= 0:
		follow_car(_follow)
	elif _span.has_area():
		_set_override(false)
		_camera.target_center = _span.get_center()
		_camera.target_zoom = _camera.zoom_for(_span)
	else:
		fit_all()


## Puts the camera on [param center] at [param zoom_level] at once (tools,
## screenshots); the automatic camera takes over again on the next recenter.
func snap_view(center: Vector2, zoom_level: float) -> void:
	_follow = -1
	_span = Rect2()
	_camera.target_center = center
	_camera.target_zoom = zoom_level
	_camera.snap()


## World point at the centre of the view.
func view_center() -> Vector2:
	return _camera.center


# --- Camera internals --------------------------------------------------------

func _on_track_set() -> void:
	_follow = -1
	_span = Rect2()
	_user_override = false
	_refit()
	_camera.target_center = _camera.fit_center
	_camera.target_zoom = _camera.fit_zoom
	_camera.snap()


func _on_car_hidden(player: int) -> void:
	if _follow == player:
		_follow = -1


func _refit() -> void:
	_camera.viewport_size = size
	if _model == null:
		return
	var bounds := _model.bounds()
	for c in _model.corners():
		bounds = bounds.expand(c.badge_position)
	_camera.compute_fit(bounds.grow(8.0))
	if not _user_override:
		if _span.has_area():
			_camera.target_center = _span.get_center()
			_camera.target_zoom = _camera.zoom_for(_span)
		elif _follow < 0:
			_camera.target_center = _camera.fit_center
			_camera.target_zoom = _camera.fit_zoom
		else:
			_camera.target_zoom = _camera.follow_zoom()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_refit()
	elif what == NOTIFICATION_EXIT_TREE:
		_animator.finish_all()


func _process(delta: float) -> void:
	if _model == null:
		return
	var token: CarToken = _tokens.get(_follow)
	if token != null and not _user_override:
		_camera.target_center = token.position + Vector2.from_angle(token.heading) * FOLLOW_LEAD
	_camera.step(delta)
	_viewport.canvas_transform = _camera.canvas_transform()
	_layers.set_zoom(_camera.zoom)
	_update_overlay_scale()


## Keeps signs and captions at a readable screen size whatever the zoom.
func _update_overlay_scale() -> void:
	_overlays.update_scale(_camera.zoom, _camera.view_rect(), world_to_screen)


func _await_camera() -> void:
	if time_scale <= 0.0:
		_camera.snap()
		return
	var waited := 0.0
	while waited < CAMERA_MOVE_SECONDS * 1.6 and not _camera.is_settled():
		if not is_inside_tree():
			return
		await get_tree().process_frame
		waited += get_process_delta_time()
		if waited >= CAMERA_MOVE_SECONDS:
			break


func _gui_input(event: InputEvent) -> void:
	if _model == null:
		return
	var mb := event as InputEventMouseButton
	if mb != null:
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_camera.zoom_at(mb.position, ZOOM_STEP)
			_set_override(true)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_camera.zoom_at(mb.position, 1.0 / ZOOM_STEP)
			_set_override(true)
		elif mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
			_dragging = mb.pressed
			if mb.double_click and mb.button_index == MOUSE_BUTTON_LEFT:
				_dragging = false
				recenter()
		accept_event()
		return
	var mm := event as InputEventMouseMotion
	if mm != null and _dragging:
		_camera.pan(mm.relative)
		_set_override(true)
		accept_event()


func _set_override(on: bool) -> void:
	if _user_override != on:
		_user_override = on
		view_changed.emit(on)
