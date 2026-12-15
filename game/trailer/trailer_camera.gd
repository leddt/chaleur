extends Node
## Cinematic camera for a BoardView (trailer only; tools/trailer/README.md).
## While locked, it owns the board camera: every frame, AFTER the board's own
## _process (process_priority 1000), it writes its centre / zoom into the
## board's BoardCamera and re-applies the canvas transform, so the race
## director's follow / span requests never fight it. The free area (insets)
## is frozen at lock time (or the full screen), so HUD panels that appear do
## not shift the framing. Moves are frame-driven (fixed 60 fps under Movie Maker).
## Reaches into BoardView internals (_camera, _viewport, _layers): debug code.

const MARGIN := 24.0 ## Screen px around a framed rect (BoardCamera.FIT_MARGIN).

## Returns the BoardView to drive (resolved every frame: screens change).
var board_getter: Callable
var locked := false
var insets := Vector4.ZERO
var center := Vector2.ZERO
var zoom := 1.0
var _saved_insets := Vector4.ZERO
var _from_center := Vector2.ZERO
var _from_zoom := 1.0
var _to_zoom := 1.0
var _target: Callable ## () -> Vector2, the centre to reach (car tracking: moving).
var _track := false ## Keep following _target after the move.
var _t := 0.0
var _dur := 0.0
var _trans := Tween.TRANS_SINE
var _ease := Tween.EASE_IN_OUT
var _drift := Vector2.ZERO ## World units / s.
var _drift_zoom := 0.0 ## Log-zoom / s (0.1 = +10 %/s).
var _shake_px := 0.0
var _shake_t := 0.0
var _shake_dur := 0.0


func _init() -> void:
	process_priority = 1000


func board() -> BoardView:
	var b: Variant = board_getter.call() if board_getter.is_valid() else null
	return b as BoardView if b is BoardView and is_instance_valid(b) else null


## Takes control at the current view. [param full_screen]: frame on the
## whole screen (HUD hidden) instead of the board's current free area.
func lock(full_screen: bool = false) -> void:
	var b := board()
	if b == null:
		push_warning("Trailer camera: no board to lock")
		return
	var cam: BoardCamera = b._camera
	if not locked:
		_saved_insets = cam.insets
		center = cam.center
		zoom = cam.zoom
	insets = Vector4.ZERO if full_screen else _saved_insets
	locked = true
	_dur = 0.0
	_track = false


## Back to the game's automatic camera (eases from the current view).
func release() -> void:
	var b := board()
	locked = false
	if b != null:
		b.set_insets(_saved_insets.x, _saved_insets.y, _saved_insets.z, _saved_insets.w)
		b.recenter()


## Moves to [param target] (a Vector2, or a Callable returning one, evaluated
## every frame) at absolute [param to_zoom] over [param seconds]. With
## [param track], keeps following a moving target after the move.
func move(target: Variant, to_zoom: float, seconds: float, track: bool = false,
		trans: Tween.TransitionType = Tween.TRANS_SINE, ease_type: Tween.EaseType = Tween.EASE_IN_OUT) -> void:
	if not locked:
		lock()
	var fixed: Vector2 = target if target is Vector2 else Vector2.ZERO
	_target = target if target is Callable else func() -> Vector2: return fixed
	_from_center = center
	_from_zoom = zoom
	_to_zoom = maxf(to_zoom, 0.001)
	_t = 0.0
	_dur = maxf(seconds, 0.0)
	_track = track
	_trans = trans
	_ease = ease_type
	_drift = Vector2.ZERO
	_drift_zoom = 0.0
	if _dur == 0.0:
		center = _target.call()
		zoom = _to_zoom


## Slow continuous move after (or instead of) a move: pan in world units/s,
## zoom in log units/s (0.05 ≈ +5 %/s). Zero both to stop.
func drift(pan_per_s: Vector2, zoom_per_s: float = 0.0) -> void:
	if not locked:
		lock()
	_drift = pan_per_s
	_drift_zoom = zoom_per_s


## Decaying shake of [param px] screen pixels over [param seconds].
func shake(px: float, seconds: float) -> void:
	_shake_px = px
	_shake_dur = maxf(seconds, 0.001)
	_shake_t = 0.0


func is_moving() -> bool:
	return locked and _t < _dur


## Zoom that shows [param world_rect] in the locked free area.
func zoom_for(world_rect: Rect2) -> float:
	var area := view_rect().grow(-MARGIN)
	var s := world_rect.size.max(Vector2.ONE)
	return maxf(minf(area.size.x / s.x, area.size.y / s.y), 0.001)


## Zoom that fits the whole track in the locked free area.
func fit_zoom() -> float:
	var b := board()
	if b == null or b.track() == null:
		return 1.0
	return zoom_for(b.track().bounds().grow(8.0))


## Free area (screen px) used while locked.
func view_rect() -> Rect2:
	var b := board()
	var size := b.size if b != null else Vector2(1280, 720)
	return Rect2(insets.x, insets.y, size.x - insets.x - insets.z, size.y - insets.y - insets.w)


func _process(delta: float) -> void:
	if not locked:
		return
	var b := board()
	if b == null:
		return
	if _dur > 0.0 and _t < _dur:
		_t = minf(_t + delta, _dur)
		var e := float(Tween.interpolate_value(0.0, 1.0, _t, _dur, _trans, _ease))
		center = _from_center.lerp(_target.call(), e)
		zoom = exp(lerpf(log(_from_zoom), log(_to_zoom), e))
	elif _track and _target.is_valid():
		center = _target.call()
	if _drift != Vector2.ZERO or _drift_zoom != 0.0:
		center += _drift * delta
		zoom *= exp(_drift_zoom * delta)
	_apply(b, delta)


func _apply(b: BoardView, delta: float) -> void:
	var offset := Vector2.ZERO
	if _shake_t < _shake_dur:
		_shake_t += delta
		var k := (1.0 - _shake_t / _shake_dur) * _shake_px / zoom
		offset = Vector2(sin(_shake_t * 71.0) + 0.5 * sin(_shake_t * 23.0), cos(_shake_t * 59.0) + 0.5 * sin(_shake_t * 31.0)) * k
	var cam: BoardCamera = b._camera
	cam.insets = insets
	cam.center = center + offset
	cam.zoom = zoom
	cam.target_center = cam.center
	cam.target_zoom = zoom
	b._follow = -1
	b._span = Rect2()
	b._viewport.canvas_transform = cam.canvas_transform()
	b._layers.set_zoom(zoom)
	b._update_overlay_scale()
