class_name BoardCamera
extends RefCounted

## Camera maths for the board: a world point shown at the centre of the free
## view area (viewport minus UI insets) at a given zoom, eased toward targets.

const MIN_ZOOM_FACTOR := 0.6 ## Of the fit zoom.
const MAX_ZOOM := 4.0
const FOLLOW_ZOOM_FACTOR := 2.2 ## Of the fit zoom.
const EASE_RATE := 5.5 ## 1/s; ~95 % of the way in 0.55 s.
const FIT_MARGIN := 24.0 ## Screen px around the track when fitting.

## Current values.
var center: Vector2 = Vector2.ZERO
var zoom: float = 1.0
## Eased-toward values.
var target_center: Vector2 = Vector2.ZERO
var target_zoom: float = 1.0
## Viewport size and insets (left, top, right, bottom), screen px.
var viewport_size: Vector2 = Vector2(1280, 720)
var insets: Vector4 = Vector4.ZERO
## Zoom that fits the whole track in the free area.
var fit_zoom: float = 1.0
var fit_center: Vector2 = Vector2.ZERO


## Free view area in screen px.
func view_rect() -> Rect2:
	var r := Rect2(insets.x, insets.y, viewport_size.x - insets.x - insets.z, viewport_size.y - insets.y - insets.w)
	if r.size.x < 64.0 or r.size.y < 64.0:
		return Rect2(Vector2.ZERO, viewport_size)
	return r


## Recomputes the fit for `world_bounds` (call on resize, insets or track change).
func compute_fit(world_bounds: Rect2) -> void:
	var area := view_rect().grow(-FIT_MARGIN)
	var size := world_bounds.size.max(Vector2.ONE)
	fit_zoom = maxf(minf(area.size.x / size.x, area.size.y / size.y), 0.01)
	fit_center = world_bounds.get_center()


func clamp_zoom(z: float) -> float:
	return clampf(z, fit_zoom * MIN_ZOOM_FACTOR, MAX_ZOOM)


## Zoom showing [param world_rect] in the free area, between the fit zoom
## and the follow zoom.
func zoom_for(world_rect: Rect2) -> float:
	var area := view_rect().grow(-FIT_MARGIN)
	var size := world_rect.size.max(Vector2.ONE)
	return clampf(minf(area.size.x / size.x, area.size.y / size.y), fit_zoom, follow_zoom())


func follow_zoom() -> float:
	return clamp_zoom(fit_zoom * FOLLOW_ZOOM_FACTOR)


## Eases current values toward targets.
func step(delta: float) -> void:
	var k := 1.0 - exp(-EASE_RATE * delta)
	zoom = lerpf(zoom, target_zoom, k)
	center = center.lerp(target_center, k)


## Jumps to the targets.
func snap() -> void:
	zoom = target_zoom
	center = target_center


func is_settled() -> bool:
	return absf(zoom - target_zoom) < 0.002 * target_zoom and center.distance_to(target_center) < 0.5


## World -> screen transform for the current values.
func canvas_transform() -> Transform2D:
	var origin := view_rect().get_center() - center * zoom
	return Transform2D(0.0, Vector2(zoom, zoom), 0.0, origin)


func screen_to_world(screen: Vector2) -> Vector2:
	return canvas_transform().affine_inverse() * screen


## Zooms by `factor` keeping the world point under `screen` fixed (immediate).
func zoom_at(screen: Vector2, factor: float) -> void:
	var anchor := screen_to_world(screen)
	zoom = clamp_zoom(zoom * factor)
	center = anchor - (screen - view_rect().get_center()) / zoom
	target_zoom = zoom
	target_center = center


## Pans by a screen-space delta (immediate).
func pan(screen_delta: Vector2) -> void:
	center -= screen_delta / zoom
	target_center = center
