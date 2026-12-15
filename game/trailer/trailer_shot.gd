extends "res://trailer/trailer_shot_race.gd"
## Base class of a trailer shot (debug only, never reachable from the game's
## UI, excluded from exports, hence no class_name). A shot is
## game/trailer/shots/<id>.gd with `extends "res://trailer/trailer_shot.gd"`,
## found by its file name (no registry): override setup() and timeline(), set
## duration. Rendered by `tools/trailer/capture.sh <id>`; API and examples in
## tools/trailer/README.md. Chain: trailer_shot_core.gd (lifecycle, clock) →
## trailer_shot_ui.gd (routes, clicks, cards, fades) → trailer_shot_race.gd
## (scenarios, flow, plan, beats, HUD) → this file (board camera).

const TrailerCamera := preload("res://trailer/trailer_camera.gd")

var _cam: TrailerCamera


## The camera driver (created on first use; drives board()).
func cam() -> TrailerCamera:
	if _cam == null:
		_cam = TrailerCamera.new()
		_cam.name = "TrailerCamera"
		_cam.board_getter = board
		add_child(_cam)
	return _cam


## Takes the board camera from the game (current view). [param full_screen]:
## frame on the whole screen (use with show_hud(false)).
func cam_lock(full_screen: bool = false) -> void:
	cam().lock(full_screen)


## Gives the camera back to the game's director (eases to its framing).
func cam_release() -> void:
	cam().release()


## Moves to world point [param center] at [param zoom_k] × the whole-track
## zoom (1 = whole track, ~2.2 = the game's follow zoom, 4+ = close-up).
func cam_to(center: Vector2, zoom_k: float, seconds: float = 1.0,
		trans: Tween.TransitionType = Tween.TRANS_SINE, ease_type: Tween.EaseType = Tween.EASE_IN_OUT) -> void:
	cam().move(center, cam().fit_zoom() * zoom_k, seconds, false, trans, ease_type)


## Frames world rect [param rect] (e.g. cars + corner) over [param seconds].
func cam_rect(rect: Rect2, seconds: float = 1.0,
		trans: Tween.TransitionType = Tween.TRANS_SINE, ease_type: Tween.EaseType = Tween.EASE_IN_OUT) -> void:
	cam().move(rect.get_center(), cam().zoom_for(rect), seconds, false, trans, ease_type)


## Moves onto car [param p] and keeps tracking it while it drives
## ([param lead] world units ahead of its nose).
func cam_car(p: int, zoom_k: float = 3.0, seconds: float = 1.0, lead: float = 20.0,
		trans: Tween.TransitionType = Tween.TRANS_SINE, ease_type: Tween.EaseType = Tween.EASE_IN_OUT) -> void:
	cam().move(func() -> Vector2: return car_point(p, lead), cam().fit_zoom() * zoom_k, seconds, true, trans, ease_type)


## Push-in (factor > 1) or pull-out (< 1) on the current centre (keeps tracking a car).
func cam_push(factor: float, seconds: float = 1.0,
		trans: Tween.TransitionType = Tween.TRANS_SINE, ease_type: Tween.EaseType = Tween.EASE_IN_OUT) -> void:
	var c := cam()
	if not c.locked:
		c.lock()
	var target: Variant = c._target if c._track and c._target.is_valid() else c.center
	c.move(target, c.zoom * factor, seconds, c._track, trans, ease_type)


## Slow continuous drift (Ken Burns): world units / s and log-zoom / s.
func cam_drift(pan_per_s: Vector2, zoom_per_s: float = 0.0) -> void:
	cam().drift(pan_per_s, zoom_per_s)


## Impact shake (screen px, decays over [param seconds]).
func cam_shake(px: float = 8.0, seconds: float = 0.35) -> void:
	cam().shake(px, seconds)


# --- Board geometry ----------------------------------------------------------

## World position of car [param p] ([param lead] units ahead of its nose).
func car_point(p: int, lead: float = 0.0) -> Vector2:
	var b := board()
	if b == null:
		return Vector2.ZERO
	var token: Node2D = b._tokens.get(p)
	if token == null:
		return b.car_position(p)
	return token.position + Vector2.from_angle(float(token.get(&"heading"))) * lead


## World position of track [param progress] (space index; fractional ok) on lane [param spot].
func track_point(progress: float, spot: float = 0.5) -> Vector2:
	var b := board()
	return b.track().pose(progress, spot).origin if b != null and b.track() != null else Vector2.ZERO


## World position of corner [param corner_id]'s sign (its badge).
func corner_point(corner_id: int) -> Vector2:
	var b := board()
	var c: TrackCorner = b.track().corner(corner_id) if b != null and b.track() != null else null
	return c.badge_position if c != null else Vector2.ZERO


## Rect around world points, grown by [param margin] world units.
func rect_around(points: Array, margin: float = 40.0) -> Rect2:
	var r := Rect2(points[0] as Vector2, Vector2.ZERO)
	for pt: Vector2 in points:
		r = r.expand(pt)
	return r.grow(margin)


## Track progress (space) of car [param p] from the public snapshot.
func car_progress(p: int) -> int:
	return int(Session.public_snapshot()["players"][p].get("progress", 0)) if Session.has_match() else 0
