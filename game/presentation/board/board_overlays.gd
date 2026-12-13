extends RefCounted

## BoardView overlays in world space: corner signs, corner popups and ghost
## (preview) cars. Signs and popups keep a readable screen size at any zoom.

const CornerBadge := preload("res://presentation/board/corner_badge.gd")
const CornerPopup := preload("res://presentation/board/corner_popup.gd")

const GHOST_ALPHA := 0.3

var badges: Node2D
var popups: Node2D
var ghosts: Node2D
var _badge_nodes: Dictionary = {} ## corner id -> badge
var _ghost_sprites: Dictionary = {} ## player -> CarSprite


func _init(p_badges: Node2D, p_popups: Node2D, p_ghosts: Node2D) -> void:
	badges = p_badges
	popups = p_popups
	ghosts = p_ghosts


## Screen scale of a corner sign at zoom [param z] in a view [param view_h]
## px tall: readable on a full board, but small previews (setup, lobby) may
## shrink them so they never smother the track.
static func badge_screen_scale(z: float, view_h: float) -> float:
	var low := clampf(view_h / 720.0 * 1.2, 0.45, 0.85)
	return clampf(z * 1.1, low, 1.5)


## Popup accent of a BoardStage.PopupKind (OK, WARN, DANGER).
static func kind_color(kind: int) -> Color:
	match kind:
		1:
			return BoardStyle.WARN_COLOR
		2:
			return BoardStyle.DANGER_COLOR
		_:
			return BoardStyle.OK_COLOR


## Rebuilds the corner signs of [param model].
func build_badges(model: TrackModel) -> void:
	for child in badges.get_children():
		child.queue_free()
	_badge_nodes.clear()
	for c in model.corners():
		var badge := CornerBadge.new()
		var line := model.corner_line(c.id)
		var side := line.a if c.badge_position.distance_to(line.a) < c.badge_position.distance_to(line.b) else line.b
		badge.limit = c.limit
		badge.number = c.number
		badge.line_center = line.center()
		badge.edge = side
		badge.outward = (side - line.center()).normalized()
		badge.nudge = c.badge_position - (line.center() + badge.outward * (TrackGeometry.ROAD_HALF_WIDTH + TrackGeometry.CORNER_BADGE_GAP))
		badge.position = c.badge_position
		badges.add_child(badge)
		_badge_nodes[c.id] = badge


## Adds a popup next to the sign of [param corner] (the caller plays it).
func corner_popup(corner: TrackCorner, text: String, accent: Color) -> CornerPopup:
	var badge: Node2D = _badge_nodes.get(corner.id)
	if badge != null:
		badge.call(&"flash", accent)
	var popup := CornerPopup.new()
	popup.text = text
	popup.accent = accent
	popup.position = corner.badge_position
	popup.set_meta(&"corner_id", corner.id)
	popups.add_child(popup)
	return popup


## Keeps signs and popups readable: [param z] = camera zoom, [param area] =
## free view rect, [param to_screen] = world -> screen.
func update_scale(z: float, area: Rect2, to_screen: Callable) -> void:
	z = maxf(z, 0.0001)
	var badge_scale := badge_screen_scale(z, area.size.y) / z
	for badge: Node2D in badges.get_children():
		badge.call(&"set_view_scale", badge_scale)
	for popup: Node2D in popups.get_children():
		var badge: Node2D = _badge_nodes.get(int(popup.get_meta(&"corner_id")))
		if badge != null:
			popup.position = badge.position
		popup.scale = Vector2(1.0 / z, 1.0 / z)
		popup.call(&"fit_inside", to_screen.call(popup.position), area, badge_scale * z)


## Translucent preview car of [param player] (lighter than the real car so
## it never reads as an obstacle).
func show_ghost(player: int, color: Color, pose: Transform2D) -> void:
	var ghost: CarSprite = _ghost_sprites.get(player)
	if ghost == null:
		ghost = CarSprite.new()
		ghost.modulate.a = GHOST_ALPHA
		ghosts.add_child(ghost)
		_ghost_sprites[player] = ghost
	ghost.body_color = color.lerp(Color.WHITE, 0.35)
	ghost.transform = pose


func hide_ghost(player: int) -> void:
	for p: int in _ghost_sprites.keys():
		if player < 0 or p == player:
			(_ghost_sprites[p] as Node).queue_free()
			_ghost_sprites.erase(p)


func has_ghost(player: int) -> bool:
	return _ghost_sprites.has(player)
