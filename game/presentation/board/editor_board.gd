class_name EditorBoard
extends BoardView

## BoardView for the track editor: the race layers (what you edit is what
## you race on) plus a world-space overlay node for editing gizmos. The
## editor's tools get the mouse first ([member input_handler]); what they
## leave pans (middle / right drag) and zooms (wheel). Rebuilding the track
## keeps the current camera, and cheap partial refreshes exist for scenery
## and colours (colours only touch uniforms and small redraws). The soft
## masks re-bake once edits settle ([constant MASK_DEBOUNCE]): a drag that
## rebuilds the track every few frames never waits on a bake, and meanwhile
## the stale shadows dim out (a moved road or tree never leaves a ghost).
##
## [codeblock]
## var board := EditorBoard.new()
## board.input_handler = func(event: InputEvent) -> bool: return tool.handle(event)
## board.add_overlay(my_gizmo_node)          # drawn above everything, world units
## board.show_track(model)                   # keeps the view after the first time
## board.refresh_layers(EditorBoard.DECOR)   # model.decorations changed in place
## [/codeblock]

## Zoom (screen px per world unit) changed: redraw screen-sized gizmos.
signal zoom_changed(zoom: float)

const BoardMasks := preload("res://presentation/board/board_masks.gd")
const BADGE_RADIUS := preload("res://presentation/board/corner_badge.gd").RADIUS
const DECOR := &"decor"
const STYLE := &"style"
const MARKINGS := &"markings"
## Seconds of quiet before the soft masks re-bake (longer than the editor's
## drag rebuild throttle, so a drag bakes once, when it pauses or ends).
const MASK_DEBOUNCE := 0.35

## (event: InputEvent) -> bool: true when an editor tool consumed the event.
var input_handler: Callable

var _last_zoom := -1.0


## Adds a node drawn above every layer of the board, in world coordinates.
func add_overlay(node: Node2D) -> void:
	_layer(node, "EditorOverlay")


## Shows [param model]; the first call fits it, later ones keep the camera.
## [param live]: mid-gesture rebuild (a drag), the road's shadow and apron
## dim out until the re-bake instead of trailing behind the moved road.
func show_track(model: TrackModel, live: bool = false) -> void:
	_layers.masks.debounce = MASK_DEBOUNCE
	if _model == null or model == null:
		set_track(model)
		return
	var keep := [_camera.center, _camera.zoom, _camera.target_center, _camera.target_zoom, _user_override]
	set_track(model)
	if live:
		_layers.masks.request(model, true, BoardMasks.DIM_ROAD)
	_camera.center = keep[0]
	_camera.zoom = keep[1]
	_camera.target_center = keep[2]
	_camera.target_zoom = keep[3]
	_user_override = keep[4]


## Repaints layers from the current model after in-place edits:
## [constant DECOR] (decorations), [constant MARKINGS] (kerbs, lines) or
## [constant STYLE] (colours and ground: every painted layer). [param live]:
## mid-gesture scenery edit, its shadows dim out until the re-bake.
func refresh_layers(what: StringName, live: bool = false) -> void:
	if _model == null:
		return
	match what:
		DECOR:
			_layers.redecorate(_model, BoardMasks.DIM_SCENERY if live else 0)
		MARKINGS:
			_layers.remark(_model)
		_:
			_layers.restyle(_model)


## World position under a point of this control.
func screen_to_world(screen: Vector2) -> Vector2:
	return _camera.screen_to_world(screen)


## Screen size of [param world_units] at the current zoom.
func world_to_px(world_units: float) -> float:
	return world_units * _camera.zoom


## Where the speed sign of [param corner] is drawn (world), as BoardView places it.
func badge_world_position(corner: TrackCorner) -> Vector2:
	var line := _model.corner_line(corner.id)
	var center := line.center()
	var bp := corner.badge_position
	var side := line.a if bp.distance_to(line.a) < bp.distance_to(line.b) else line.b
	var outward := (side - center).normalized()
	var nudge := bp - (center + outward * (TrackGeometry.ROAD_HALF_WIDTH + TrackGeometry.CORNER_BADGE_GAP))
	var z := maxf(_camera.zoom, 0.0001)
	var badge_scale := Overlays.badge_screen_scale(z, _camera.view_rect().size.y) / z
	return side + outward * (BADGE_RADIUS + 5.0) * badge_scale + nudge


## Screen radius of a speed sign.
func badge_screen_radius() -> float:
	return BADGE_RADIUS * Overlays.badge_screen_scale(_camera.zoom, _camera.view_rect().size.y)


func _process(delta: float) -> void:
	super(delta)
	if not is_equal_approx(_camera.zoom, _last_zoom):
		_last_zoom = _camera.zoom
		zoom_changed.emit(_last_zoom)


func _gui_input(event: InputEvent) -> void:
	if _model != null and input_handler.is_valid() and bool(input_handler.call(event)):
		accept_event()
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		accept_event()  # left button belongs to the tools (no pan, no double-click recentre)
		return
	super(event)

