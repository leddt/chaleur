extends Node2D

## Paint on the asphalt: kerbs, lane divider, subtle space separators, corner
## lines, the chequered start/finish line and start-grid boxes. Static.

const KerbPainter := preload("res://presentation/board/kerb_painter.gd")

const SEPARATOR_WIDTH := 1.3
const SEPARATOR_ALPHA := 0.5
const SEPARATOR_INSET := 2.5
const LANE_DASH := 6.0
const LANE_GAP := 8.0
const LANE_WIDTH := 1.4
const LANE_ALPHA := 0.4
const CORNER_LINE_WIDTH := 4.0
const CHECKER_COLUMNS := 14
const GRID_MARK_COLOR := Color(0.96, 0.96, 0.98, 0.7)

var _model: TrackModel


func setup(model: TrackModel) -> void:
	_model = model
	queue_redraw()


func _draw() -> void:
	if _model == null:
		return
	KerbPainter.draw(self, _model)
	_draw_lane_divider()
	_draw_separators()
	_draw_start_grid()
	_draw_checkers(_model.start_line())
	for c in _model.corners():
		_draw_corner_line(_model.corner_line(c.id))


func _draw_lane_divider() -> void:
	var color := _model.style.centerline
	color.a *= LANE_ALPHA
	var pts := TrackSegmenter.unique_loop(_model.baked_points())
	pts.append(pts[0])
	var carry := 0.0
	var drawing := true
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var seg_len := a.distance_to(b)
		var t := 0.0
		while t < seg_len:
			var left := (LANE_DASH if drawing else LANE_GAP) - carry
			var t1 := minf(t + left, seg_len)
			if drawing:
				draw_line(a.lerp(b, t / seg_len), a.lerp(b, t1 / seg_len), color, LANE_WIDTH, true)
			carry += t1 - t
			if t1 - t >= left - 0.0001:
				carry = 0.0
				drawing = not drawing
			t = t1


func _draw_separators() -> void:
	var color := _model.style.space_edge
	color.a *= SEPARATOR_ALPHA
	for g in _model.space_count():
		if g == _model.start_geom or _model.geom_frontier_is_corner_line(g):
			continue
		var line := _model.frontier_line(g)
		var dir := (line.b - line.a).normalized()
		draw_line(line.a + dir * SEPARATOR_INSET, line.b - dir * SEPARATOR_INSET, color, SEPARATOR_WIDTH, true)


func _draw_corner_line(line: TrackLine) -> void:
	var dir := (line.b - line.a).normalized()
	var a := line.a - dir * 1.5
	var b := line.b + dir * 1.5
	draw_line(a, b, Color(0, 0, 0, 0.55), CORNER_LINE_WIDTH + 2.5, true)
	draw_line(a, b, _model.style.corner_line, CORNER_LINE_WIDTH, true)


## Two rows of black/white squares straddling the line.
func _draw_checkers(line: TrackLine) -> void:
	var across := line.b - line.a
	var cell := across.length() / float(CHECKER_COLUMNS)
	var u := across.normalized()
	var f := line.forward.normalized()
	draw_line(line.a - f * cell * 1.15, line.b - f * cell * 1.15, Color(0, 0, 0, 0.35), 1.2, true)
	for row in 2:
		for col in CHECKER_COLUMNS:
			var o := line.a + u * (cell * col) + f * (cell * (row - 1))
			var quad := PackedVector2Array([o, o + u * cell, o + u * cell + f * cell, o + f * cell])
			draw_colored_polygon(quad, Color("f4f1e8") if (row + col) % 2 == 0 else Color("1b1c20"))


## Bracket markers at the grid slots behind the start line (v1 placement).
func _draw_start_grid() -> void:
	var n := _model.space_count()
	var lateral := TrackGeometry.spot_lateral()
	for row in mini(TrackGeometry.START_GRID_SPACES, n):
		var geom := posmod(_model.start_geom - 1 - row, n)
		var fr := _model.segmentation.frontiers[posmod(geom + 1, n)]
		var fwd := fr.tangent.normalized()
		var race_side := -fr.inside_normal if _model.geom_race_line_flipped(geom) else fr.inside_normal
		_grid_marker(fr.center - fwd * 4.0 + race_side * lateral, fwd)
		_grid_marker(fr.center - fwd * (4.0 + TrackGeometry.OUTER_SPOT_ALONG_OFFSET) - race_side * lateral, fwd)


func _grid_marker(center: Vector2, fwd: Vector2) -> void:
	var right := Vector2(-fwd.y, fwd.x)
	var half_w := 8.5
	var arm := 6.0
	draw_line(center - right * half_w, center + right * half_w, GRID_MARK_COLOR, 2.0, true)
	draw_line(center - right * half_w - fwd * arm, center - right * half_w + fwd, GRID_MARK_COLOR, 2.0, true)
	draw_line(center + right * half_w - fwd * arm, center + right * half_w + fwd, GRID_MARK_COLOR, 2.0, true)
