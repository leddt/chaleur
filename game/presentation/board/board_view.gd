class_name BoardView
extends Control

## Reusable race board: draws a TrackModel (ground, road, kerbs, markings,
## scenery, clouds, corner signs) and animated cars, with a fit/follow camera
## that respects UI insets. See README.md in this folder for the director API.

enum MoveEffect { NORMAL, SLIPSTREAM }
enum PopupKind { OK, WARN, DANGER }

## The user panned/zoomed by hand (true) or the view returned to automatic.
signal view_changed(user_override: bool)
## A moving car reached the space at `progress` (one per space; SFX ticks).
signal car_entered_space(player: int, progress: int)

const Animator := preload("res://presentation/board/board_animator.gd")
const GroundLayer := preload("res://presentation/board/ground_layer.gd")
const RoadLayer := preload("res://presentation/board/road_layer.gd")
const MarkingsLayer := preload("res://presentation/board/markings_layer.gd")
const DecorLayer := preload("res://presentation/board/decor_layer.gd")
const CloudLayer := preload("res://presentation/board/cloud_layer.gd")
const SkidMarks := preload("res://presentation/board/skid_marks.gd")
const CornerBadge := preload("res://presentation/board/corner_badge.gd")
const CornerPopup := preload("res://presentation/board/corner_popup.gd")

const ZOOM_STEP := 1.15
const FOLLOW_LEAD := 26.0
const CAMERA_MOVE_SECONDS := 0.75
const POPUP_HOLD := 2.4
const GHOST_ALPHA := 0.45

## Multiplies every animation duration (Settings.anim_speed); 0 = instant.
var time_scale: float = 1.0:
	set(value):
		time_scale = value
		_animator.time_scale = value

var _model: TrackModel
var _camera := BoardCamera.new()
var _animator := Animator.new(self)
var _viewport: SubViewport
var _ground: Node2D
var _road: Node2D
var _markings: Node2D
var _decor: Node2D
var _skids: Node2D
var _ghosts: Node2D
var _cars: Node2D
var _fx: Node2D
var _clouds: Node2D
var _badges: Node2D
var _popups: Node2D
var _tokens: Dictionary = {} ## player -> CarToken
var _ghost_sprites: Dictionary = {} ## player -> CarSprite
var _badge_nodes: Dictionary = {} ## corner id -> badge
var _follow := -1
var _user_override := false
var _dragging := false


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	var container := SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(container)
	_viewport = SubViewport.new()
	_viewport.handle_input_locally = false
	_viewport.disable_3d = true
	container.add_child(_viewport)
	_ground = _layer(GroundLayer.new(), "Ground")
	_road = _layer(RoadLayer.new(), "Road")
	_markings = _layer(MarkingsLayer.new(), "Markings")
	_decor = _layer(DecorLayer.new(), "Decor")
	_skids = _layer(SkidMarks.new(), "SkidMarks")
	_ghosts = _layer(Node2D.new(), "Ghosts")
	_cars = _layer(Node2D.new(), "Cars")
	_fx = _layer(Node2D.new(), "Fx")
	_clouds = _layer(CloudLayer.new(), "Clouds")
	_badges = _layer(Node2D.new(), "Badges")
	_popups = _layer(Node2D.new(), "Popups")
	_animator.skids = _skids
	_animator.fx_layer = _fx
	_animator.space_entered = func(p: int, progress: int) -> void: car_entered_space.emit(p, progress)


# --- Setup -----------------------------------------------------------------

## Shows a track (removes cars, ghosts and marks) and fits the camera to it.
func set_track(model: TrackModel) -> void:
	_model = model
	_animator.model = model
	clear_cars()
	_skids.clear()
	for layer: Node2D in [_ground, _road, _markings, _decor, _clouds]:
		layer.call(&"setup", model)
	_build_badges()
	_follow = -1
	_user_override = false
	_refit()
	_camera.target_center = _camera.fit_center
	_camera.target_zoom = _camera.fit_zoom
	_camera.snap()


func track() -> TrackModel:
	return _model


## Screen pixels covered by the HUD on each side; the camera frames the rest.
func set_insets(left: float, top: float, right: float, bottom: float) -> void:
	_camera.insets = Vector4(left, top, right, bottom)
	_refit()


## Adds (or restyles) the car of `player`, drawn in `color` with plate `number`.
func add_car(player: int, color: Color, number: int) -> void:
	var token: CarToken = _tokens.get(player)
	if token == null:
		token = CarToken.new()
		_cars.add_child(token)
		_tokens[player] = token
		_animator.place(token, -1.0, 0.0)
	token.setup(player, color, number)


func clear_cars() -> void:
	for token: CarToken in _tokens.values():
		token.queue_free()
	_tokens.clear()
	hide_ghost()


## Instantly places cars. `positions`: {player: {"progress", "spot"}} or an
## Array of {"p", "progress", "spot"} (event wire format).
func place_cars(positions: Variant) -> void:
	var entries: Array = (positions as Dictionary).keys() if positions is Dictionary else positions
	for entry: Variant in entries:
		var pos: Dictionary = positions[entry] if positions is Dictionary else entry
		var p := int(entry) if positions is Dictionary else int(pos.get("p", -1))
		if _tokens.has(p):
			_animator.place(_tokens[p], float(pos.get("progress", 0)), float(pos.get("spot", 0)))


# --- Car animations (awaitable) ---------------------------------------------

## Drives `player` through `path` (progress values, in order). `spots`: one per
## path entry, or just the final spot, or empty to keep the lane.
func move_car(player: int, path: Array[int], spots: Array[int] = [], duration_scale: float = 1.0,
		effect: MoveEffect = MoveEffect.NORMAL) -> void:
	if _tokens.has(player):
		await _animator.move(_tokens[player], path, spots, duration_scale, effect == MoveEffect.SLIPSTREAM)


## Blocked: the car lunges at the car ahead and springs back.
func bump_car(player: int) -> void:
	if _tokens.has(player):
		await _animator.bump(_tokens[player])


## Spin-out: two turns while sliding back to `back_to` = {"progress", "spot"}.
func spin_out_car(player: int, back_to: Dictionary) -> void:
	if _tokens.has(player):
		await _animator.spin_out(_tokens[player], float(back_to.get("progress", 0)), float(back_to.get("spot", 0)))


## Confetti and flash when `player` takes the chequered flag.
func celebrate_finish(player: int) -> void:
	if _tokens.has(player):
		await _animator.celebrate(_tokens[player])


# --- Markers -----------------------------------------------------------------

## Translucent preview car of `player` at a position (e.g. slipstream target).
func show_ghost(player: int, progress: float, spot: float) -> void:
	var ghost: CarSprite = _ghost_sprites.get(player)
	if ghost == null:
		ghost = CarSprite.new()
		ghost.modulate.a = GHOST_ALPHA
		_ghosts.add_child(ghost)
		_ghost_sprites[player] = ghost
	var token: CarToken = _tokens.get(player)
	ghost.body_color = token.body_color() if token != null else Color.WHITE
	ghost.transform = _model.pose(progress, spot)


## Hides the ghost of `player`, or every ghost with -1.
func hide_ghost(player: int = -1) -> void:
	for p: int in _ghost_sprites.keys():
		if player < 0 or p == player:
			(_ghost_sprites[p] as Node).queue_free()
			_ghost_sprites.erase(p)


## Pulsing ring under `player`'s car (only one car at a time).
func highlight_car(player: int) -> void:
	for p: int in _tokens.keys():
		(_tokens[p] as CarToken).set_highlighted(p == player)


func clear_highlight() -> void:
	highlight_car(-1)


## Caption next to a corner sign; returns once it has popped in (it fades by itself).
func corner_popup(corner_id: int, text: String, kind: PopupKind = PopupKind.OK) -> void:
	var c := _model.corner(corner_id) if _model != null else null
	if c == null:
		return
	var accent := _kind_color(kind)
	var badge: Node2D = _badge_nodes.get(corner_id)
	if badge != null:
		badge.call(&"flash", accent)
	var popup := CornerPopup.new()
	popup.text = text
	popup.accent = accent
	popup.position = c.badge_position
	popup.set_meta(&"corner_id", corner_id)
	_popups.add_child(popup)
	_update_overlay_scale()
	await popup.play(POPUP_HOLD, maxf(time_scale, 0.0))


# --- Camera ------------------------------------------------------------------

## Follows `player` (closer zoom); returns when the camera has arrived.
func focus_car(player: int) -> void:
	follow_car(player)
	await _await_camera()


## Starts following `player` without waiting (-1 stops following).
func follow_car(player: int) -> void:
	_follow = player if _tokens.has(player) else -1
	_set_override(false)
	_camera.target_zoom = _camera.follow_zoom() if _follow >= 0 else _camera.fit_zoom


## Frames the whole track; returns when the camera has arrived.
func fit_all() -> void:
	_follow = -1
	_set_override(false)
	_camera.target_center = _camera.fit_center
	_camera.target_zoom = _camera.fit_zoom
	await _await_camera()


## Back to the automatic view after manual pan/zoom.
func recenter() -> void:
	if _follow >= 0:
		follow_car(_follow)
	else:
		fit_all()


func is_user_override() -> bool:
	return _user_override


## Current world-to-screen transform (to anchor UI on cars or corners).
func world_to_screen(world: Vector2) -> Vector2:
	return _camera.canvas_transform() * world


## World position of a car (or Vector2.ZERO if unknown).
func car_position(player: int) -> Vector2:
	var token: CarToken = _tokens.get(player)
	return token.position if token != null else Vector2.ZERO


## Current zoom (screen px per world unit).
func zoom() -> float:
	return _camera.zoom


# --- Internals ---------------------------------------------------------------

func _layer(node: Node2D, layer_name: String) -> Node2D:
	node.name = layer_name
	_viewport.add_child(node)
	return node


func _build_badges() -> void:
	for child in _badges.get_children():
		child.queue_free()
	_badge_nodes.clear()
	for c in _model.corners():
		var badge := CornerBadge.new()
		var line := _model.corner_line(c.id)
		var side := line.a if c.badge_position.distance_to(line.a) < c.badge_position.distance_to(line.b) else line.b
		badge.limit = c.limit
		badge.number = c.number
		badge.line_center = line.center()
		badge.edge = side
		badge.outward = (side - line.center()).normalized()
		badge.nudge = c.badge_position - (line.center() + badge.outward * (TrackGeometry.ROAD_HALF_WIDTH + TrackGeometry.CORNER_BADGE_GAP))
		badge.position = c.badge_position
		_badges.add_child(badge)
		_badge_nodes[c.id] = badge


func _refit() -> void:
	_camera.viewport_size = size
	if _model == null:
		return
	var bounds := _model.bounds()
	for c in _model.corners():
		bounds = bounds.expand(c.badge_position)
	_camera.compute_fit(bounds.grow(8.0))
	if not _user_override:
		if _follow < 0:
			_camera.target_center = _camera.fit_center
			_camera.target_zoom = _camera.fit_zoom
		else:
			_camera.target_zoom = _camera.follow_zoom()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_refit()


func _process(delta: float) -> void:
	if _model == null:
		return
	var token: CarToken = _tokens.get(_follow)
	if token != null and not _user_override:
		_camera.target_center = token.position + Vector2.from_angle(token.heading) * FOLLOW_LEAD
	_camera.step(delta)
	_viewport.canvas_transform = _camera.canvas_transform()
	_update_overlay_scale()


## Keeps signs and captions at a readable screen size whatever the zoom.
func _update_overlay_scale() -> void:
	var z := maxf(_camera.zoom, 0.0001)
	var badge_scale := clampf(z * 1.1, 0.85, 1.5) / z
	for badge: Node2D in _badges.get_children():
		badge.call(&"set_view_scale", badge_scale)
	var area := _camera.view_rect()
	for popup: Node2D in _popups.get_children():
		var badge: Node2D = _badge_nodes.get(int(popup.get_meta(&"corner_id")))
		if badge != null:
			popup.position = badge.position
		popup.scale = Vector2(1.0 / z, 1.0 / z)
		popup.call(&"fit_inside", world_to_screen(popup.position), area, badge_scale * z)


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


static func _kind_color(kind: PopupKind) -> Color:
	match kind:
		PopupKind.WARN:
			return BoardStyle.WARN_COLOR
		PopupKind.DANGER:
			return BoardStyle.DANGER_COLOR
		_:
			return BoardStyle.OK_COLOR
