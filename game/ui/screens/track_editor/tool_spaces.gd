extends RefCounted
## Cases / Secteurs tool: pick a space (or its sector), drag a corner's speed
## sign to nudge it (badge offset). Corner, kerb and start-line edits are in
## the inspector (and below, for the keyboard).

const SpaceEdit := preload("res://ui/screens/track_editor/space_edit.gd")

const BADGE_HIT_PAD_PX := 3.0

var ctx: RefCounted ## editor_tools.gd
var _badge: TrackDocument.CornerSpec
var _badge_start_offset := Vector2.ZERO
var _badge_start_world := Vector2.ZERO
## World position of the dragged sign (overlay feedback until the model catches up).
var drag_badge_world := Vector2.ZERO
var _badge_world0 := Vector2.ZERO


func _init(p_ctx: RefCounted) -> void:
	ctx = p_ctx


func handle(event: InputEvent) -> bool:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_press(mb.position)
		elif _badge != null:
			_badge = null
			ctx.ed.end_gesture(TrackEditorDoc.GEOMETRY)
		return true
	var mm := event as InputEventMouseMotion
	if mm != null and _badge != null:
		var delta: Vector2 = ctx.to_world(mm.position) - _badge_start_world
		_badge.badge_offset = (_badge_start_offset + delta).clamp(-Vector2.ONE * TrackDocGuard.MAX_COORD,
				Vector2.ONE * TrackDocGuard.MAX_COORD)
		drag_badge_world = _badge_world0 + delta
		ctx.ed.notify(TrackEditorDoc.GEOMETRY)
		return true
	return false


func dragging_badge() -> bool:
	return _badge != null


## Adds or removes the corner on the selected space.
func toggle_corner(limit: int = SpaceEdit.DEFAULT_LIMIT) -> void:
	var s: int = ctx.st.space
	if s < 0 or not ctx.edit():
		return
	SpaceEdit.toggle_corner(ctx.ed.doc, s, limit)
	ctx.ed.notify(TrackEditorDoc.GEOMETRY)


func set_start_here() -> void:
	var s: int = ctx.st.space
	if s < 0 or not ctx.edit():
		return
	SpaceEdit.set_start_after(ctx.ed.doc, ctx.st.space_count(), s)
	ctx.ed.notify(TrackEditorDoc.GEOMETRY)


func set_kerb(inside: bool, outside: bool) -> void:
	var s: int = ctx.st.space
	if s < 0 or not ctx.edit():
		return
	SpaceEdit.set_kerb(ctx.ed.doc, s, inside, outside)
	ctx.ed.notify(TrackEditorDoc.KERBS)


## Race line of the selected sector on the other side.
func toggle_sector_flip() -> void:
	var list := SpaceEdit.sectors(ctx.ed.doc, ctx.st.space_count())
	var i: int = ctx.st.sector
	if i < 0 or i >= list.size() or not ctx.edit():
		return
	SpaceEdit.toggle_flip(ctx.ed.doc, int(list[i]["key"]))
	ctx.ed.notify(TrackEditorDoc.GEOMETRY)


func _press(screen: Vector2) -> void:
	var st: TrackEditorState = ctx.st
	var model := st.model
	if model == null:
		return
	if st.mode == TrackEditorState.Mode.SPACES and _try_badge(model, screen):
		return
	var s := SpaceEdit.space_at(model.segmentation, ctx.to_world(screen))
	if st.mode == TrackEditorState.Mode.SECTORS:
		st.space = s
		st.select_sector(-1 if s < 0 else SpaceEdit.sector_index_at(ctx.ed.doc, st.space_count(), s))
	else:
		st.select_space(s)


func _try_badge(model: TrackModel, screen: Vector2) -> bool:
	var board: EditorBoard = ctx.board
	var reach := board.badge_screen_radius() + BADGE_HIT_PAD_PX
	for c in model.corners():
		var world := board.badge_world_position(c)
		if screen.distance_to(board.world_to_screen(world)) > reach:
			continue
		ctx.st.select_space(c.geom_space)
		var spec := SpaceEdit.corner_at(ctx.ed.doc, c.geom_space)
		if spec != null and ctx.begin():
			_badge = spec
			_badge_start_offset = spec.badge_offset
			_badge_start_world = ctx.to_world(screen)
			_badge_world0 = world
			drag_badge_world = world
		return true
	return false
