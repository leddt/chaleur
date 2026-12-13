extends Control

## Stage of the race board (BoardView = this + the camera, board_view.gd):
## the SubViewport layers of a TrackModel (ground, road, kerbs, markings,
## scenery, clouds, corner signs), the cars and their animations, ghosts,
## highlights and corner popups. See README.md in this folder.

enum MoveEffect { NORMAL, SLIPSTREAM }
enum PopupKind { OK, WARN, DANGER }

## A moving car reached the space at `progress` (one per space; SFX ticks).
signal car_entered_space(player: int, progress: int)

const Animator := preload("res://presentation/board/board_animator.gd")
const BoardLayers := preload("res://presentation/board/board_layers.gd")
const SkidMarks := preload("res://presentation/board/skid_marks.gd")
const Overlays := preload("res://presentation/board/board_overlays.gd")

const POPUP_HOLD := 2.4
const FADE_SECONDS := 0.5

## Multiplies every animation duration (Settings.anim_speed); 0 = instant.
var time_scale: float = 1.0:
	set(value):
		time_scale = value
		_animator.time_scale = value

var _model: TrackModel
var _camera := BoardCamera.new()
var _animator := Animator.new(self)
var _viewport: SubViewport
var _layers := BoardLayers.new()
var _skids: Node2D
var _cars: Node2D
var _fx: Node2D
var _overlays: Overlays
var _tokens: Dictionary = {} ## player -> CarToken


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
	add_child(_layers.masks)
	_layer(_layers.ground, "Ground")
	_layer(_layers.road, "Road")
	_layer(_layers.markings, "Markings")
	_layer(_layers.decor, "Decor")
	_skids = _layer(SkidMarks.new(), "SkidMarks")
	var ghosts := _layer(Node2D.new(), "Ghosts")
	_cars = _layer(Node2D.new(), "Cars")
	_fx = _layer(Node2D.new(), "Fx")
	_layer(_layers.clouds, "Clouds")
	var badges := _layer(Node2D.new(), "Badges")
	_overlays = Overlays.new(badges, _layer(Node2D.new(), "Popups"), ghosts)
	_animator.skids = _skids
	_animator.fx_layer = _fx
	_animator.space_entered = func(p: int, progress: int) -> void: car_entered_space.emit(p, progress)


# --- Setup -----------------------------------------------------------------

## Shows a track (removes cars, ghosts and marks) and fits the camera to it.
## The soft masks (shadows, apron) bake right after and fade in; a new
## version of the same track keeps the current ones until then.
func set_track(model: TrackModel) -> void:
	var same_track := _model != null and model != null and _model.id == model.id
	_model = model
	_animator.model = model
	clear_cars()
	_skids.clear()
	_layers.setup(model, same_track)
	_overlays.build_badges(model)
	_on_track_set()


## A soft-mask bake is scheduled or running (tools, tests).
func masks_pending() -> bool:
	return _layers.masks.is_baking()


## Waits until the board's soft masks are baked and faded in (screenshots).
func masks_settled() -> void:
	while is_inside_tree() and not _layers.masks.is_settled():
		await get_tree().process_frame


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


## Shows or hides the car of [param player] (Hall of Fame cars leave the
## board, DESIGN §2.5); fades when [param animate].
func set_car_visible(player: int, shown: bool, animate: bool = false) -> void:
	var token: CarToken = _tokens.get(player)
	if token == null or token.visible == shown:
		return
	if not shown:
		_on_car_hidden(player)
	await _animator.show_token(token, shown, FADE_SECONDS * time_scale if animate and is_inside_tree() else 0.0)


func is_car_visible(player: int) -> bool:
	var token: CarToken = _tokens.get(player)
	return token != null and token.visible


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
	var token: CarToken = _tokens.get(player)
	_overlays.show_ghost(player, token.body_color() if token != null else Color.WHITE, _model.pose(progress, spot))


## Hides the ghost of `player`, or every ghost with -1.
func hide_ghost(player: int = -1) -> void:
	_overlays.hide_ghost(player)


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
	var popup := _overlays.corner_popup(c, text, Overlays.kind_color(kind))
	_update_overlay_scale()
	await popup.play(POPUP_HOLD, maxf(time_scale, 0.0))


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


## Camera hooks (BoardView overrides them).
func _refit() -> void:
	pass


func _on_track_set() -> void:
	pass


func _on_car_hidden(_player: int) -> void:
	pass


func _update_overlay_scale() -> void:
	pass
