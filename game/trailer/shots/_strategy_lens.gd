extends Node
## Trailer helper for the "strategy" shots (S02, S03, S06, S11, S21; debug
## only, not a shot: the capture lists skip files starting with "_"). A UI
## "lens": zooms the WHOLE frame (HUD, panels and board alike) by driving the
## root viewport's global canvas transform, so push-ins on menus and cockpit
## panels are re-rendered sharp by Godot instead of cropped from the movie.
## Input is unaffected: GUI hit tests and the shot's pushed clicks stay in the
## unzoomed layout (canvas) coordinates, so click(control) keeps working.
##   var lens := Lens.attach(self)                    # in setup()
##   lens.set_view(Vector2(640, 520), 1.3)            # canvas point at the centre, zoom
##   lens.move(Vector2(800, 560), 1.45, 3.0)          # non-blocking push / pan
## Points are logical canvas coordinates (1280x720; Control.get_global_rect()).
## The view is clamped so the frame never shows outside the screen.

## Canvas point shown at the centre of the frame.
var focus := Vector2(640, 360)
## Zoom factor (1 = the normal full frame).
var zoom := 1.0
var _tween: Tween
var _drift_pan := Vector2.ZERO
var _drift_zoom := 0.0


## Creates the lens under [param shot] (survives scene changes with it).
static func attach(shot: Node) -> Node:
	var lens: Node = (load("res://trailer/shots/_strategy_lens.gd") as GDScript).new()
	lens.name = "StrategyLens"
	shot.add_child(lens)
	return lens


func _ready() -> void:
	process_priority = 1000  # after the game's own per-frame layout
	_apply()


## Logical size of the frame (1280x720 with the project's stretch).
func frame_size() -> Vector2:
	return get_viewport().get_visible_rect().size


## Jumps to a view now.
func set_view(p_focus: Vector2, p_zoom: float) -> void:
	_kill()
	focus = p_focus
	zoom = p_zoom
	_apply()


## Eases to a view over [param seconds] (non-blocking; returns the tween).
func move(p_focus: Vector2, p_zoom: float, seconds: float,
		trans: Tween.TransitionType = Tween.TRANS_SINE, ease_type: Tween.EaseType = Tween.EASE_IN_OUT) -> Tween:
	_kill()
	_tween = create_tween().set_parallel().set_trans(trans).set_ease(ease_type)
	_tween.tween_property(self, ^"focus", p_focus, seconds)
	_tween.tween_property(self, ^"zoom", p_zoom, seconds)
	return _tween


## Slow continuous drift on top of the moves (canvas px / s, log-zoom / s).
func drift(pan_per_s: Vector2, zoom_per_s: float = 0.0) -> void:
	_drift_pan = pan_per_s
	_drift_zoom = zoom_per_s


## Centre of [param c] in canvas coordinates (layout, unzoomed).
static func center_of(c: Control) -> Vector2:
	return c.get_global_rect().get_center() if c != null else Vector2(640, 360)


## Back to the normal frame.
func reset() -> void:
	set_view(frame_size() * 0.5, 1.0)
	drift(Vector2.ZERO)


func _process(delta: float) -> void:
	if _drift_pan != Vector2.ZERO or _drift_zoom != 0.0:
		focus += _drift_pan * delta
		zoom *= exp(_drift_zoom * delta)
	_apply()


func _exit_tree() -> void:
	get_viewport().global_canvas_transform = Transform2D.IDENTITY


func _kill() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func _apply() -> void:
	if not is_inside_tree():
		return
	var size := frame_size()
	var z := maxf(zoom, 1.0)
	var half := size * 0.5 / z
	var f := Vector2(clampf(focus.x, half.x, size.x - half.x), clampf(focus.y, half.y, size.y - half.y))
	# screen = z * canvas + o, with f landing on the centre of the frame.
	var o := size * 0.5 - f * z
	get_viewport().global_canvas_transform = Transform2D(0.0, Vector2(z, z), 0.0, o)
