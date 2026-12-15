extends RefCounted
## Tracé tool: select / drag control points and their handles, insert on the
## curve, remove (right click), cycle the type (double click), tension
## (Ctrl + wheel). Ported from v1 spline_track_editor.gd.

const SplineEdit := preload("res://ui/screens/track_editor/spline_edit.gd")

const POINT_HIT_PX := 14.0
const HANDLE_HIT_PX := 12.0
const CURVE_HIT_PX := 14.0
const TENSION_STEP := 0.05

var ctx: RefCounted ## editor_tools.gd
var _drag := "" ## "", "point", "in", "out"


func _init(p_ctx: RefCounted) -> void:
	ctx = p_ctx


func handle(event: InputEvent) -> bool:
	var spline: TrackSpline = ctx.ed.doc.spline
	var mb := event as InputEventMouseButton
	if mb != null:
		var world: Vector2 = ctx.to_world(mb.position)
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_press(spline, world, mb.double_click)
			elif _drag != "":
				_drag = ""
				ctx.ed.end_gesture(TrackEditorDoc.GEOMETRY)
			return true
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			return _remove_at(spline, world)
		if mb.ctrl_pressed and mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			nudge_tension(TENSION_STEP if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -TENSION_STEP)
			return true
		return false
	var mm := event as InputEventMouseMotion
	if mm != null and _drag != "":
		_continue(spline, ctx.to_world(mm.position))
		return true
	return false


## Changes the selected point's type (keys 1 / 2 / 3, inspector).
func set_type(t: TrackSpline.PointType) -> void:
	var i: int = ctx.st.point
	if ctx.ed.doc.spline.get_point(i).type == t or not ctx.edit():
		return
	SplineEdit.set_type(ctx.ed.doc.spline, i, t)
	ctx.ed.notify(TrackEditorDoc.GEOMETRY)


func nudge_tension(delta: float) -> void:
	var spline: TrackSpline = ctx.ed.doc.spline
	var cp := spline.get_point(ctx.st.point)
	if cp.type != TrackSpline.PointType.TENSION or not ctx.edit(&"tension"):
		return
	SplineEdit.set_tension(spline, ctx.st.point, cp.tension + delta)
	ctx.ed.notify(TrackEditorDoc.GEOMETRY)


## Deletes the selected point (Suppr, inspector).
func delete_selected() -> void:
	_remove_index(ctx.ed.doc.spline, ctx.st.point)


func is_dragging() -> bool:
	return _drag != ""


func _press(spline: TrackSpline, world: Vector2, double: bool) -> void:
	var hit := SplineEdit.nearest_point(spline, world, ctx.px(POINT_HIT_PX))
	if double and hit >= 0:
		ctx.st.select_point(hit)
		set_type(SplineEdit.next_type(spline.get_point(hit).type))
		return
	var handle := _handle_at(spline, ctx.st.point, world)
	if handle != "":
		if ctx.begin():
			_drag = handle
		return
	if hit >= 0:
		ctx.st.select_point(hit)
		if ctx.begin():
			_drag = "point"
		return
	if SplineEdit.distance_to_curve(spline, world) > ctx.px(CURVE_HIT_PX):
		return
	if spline.point_count() >= TrackDocGuard.MAX_POINTS:
		ctx.warn(Txt.Editor.POINT_MAX_REASON % TrackDocGuard.MAX_POINTS)
		return
	if ctx.begin():
		var i := SplineEdit.insert_near(spline, ctx.clamp_world(world))
		if i >= 0:
			_drag = "point"
			ctx.st.select_point(i)
			ctx.ed.notify(TrackEditorDoc.GEOMETRY)


func _continue(spline: TrackSpline, raw_world: Vector2) -> void:
	var world: Vector2 = ctx.clamp_world(raw_world)
	var i: int = ctx.st.point
	var cp := spline.get_point(i)
	match _drag:
		"point":
			cp.position = world
		"out":
			if cp.type == TrackSpline.PointType.TENSION:
				SplineEdit.set_tension(spline, i, SplineEdit.tension_from_handle(spline, i, world))
			else:
				SplineEdit.set_out_handle_world(spline, i, world)
		"in":
			SplineEdit.set_in_handle_world(spline, i, world)
	var m := Vector2.ONE * TrackDocGuard.MAX_COORD
	cp.in_handle = cp.in_handle.clamp(-m, m)
	cp.out_handle = cp.out_handle.clamp(-m, m)
	ctx.ed.notify(TrackEditorDoc.GEOMETRY)


## "out" / "in" when [param world] is on a handle of point [param i] (TENSION: both mean "out").
func _handle_at(spline: TrackSpline, i: int, world: Vector2) -> String:
	if i < 0 or i >= spline.point_count():
		return ""
	var cp := spline.get_point(i)
	if cp.type == TrackSpline.PointType.AUTO_SMOOTH:
		return ""
	var r: float = ctx.px(HANDLE_HIT_PX)
	if world.distance_to(SplineEdit.out_handle_world(spline, i)) <= r:
		return "out"
	if world.distance_to(SplineEdit.in_handle_world(spline, i)) <= r:
		return "in" if cp.type == TrackSpline.PointType.FREE else "out"
	return ""


func _remove_at(spline: TrackSpline, world: Vector2) -> bool:
	var hit := SplineEdit.nearest_point(spline, world, ctx.px(POINT_HIT_PX))
	if hit < 0:
		return false
	_remove_index(spline, hit)
	return true


func _remove_index(spline: TrackSpline, i: int) -> void:
	if spline.point_count() <= TrackSpline.MIN_POINTS:
		ctx.warn(Txt.Editor.POINT_MIN_REASON)
		return
	if not ctx.edit():
		return
	SplineEdit.remove(spline, i)
	var sel: int = ctx.st.point
	if sel > i or sel >= spline.point_count():
		sel -= 1
	ctx.st.select_point(clampi(sel, 0, spline.point_count() - 1))
	ctx.ed.notify(TrackEditorDoc.GEOMETRY)
