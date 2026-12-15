extends "res://ui/screens/track_editor/inspector_base.gd"
## Tracé inspector: selected control point (type, tension, delete) and the
## segmentation (algorithm, automatic length or fixed space count).

const SplineEdit := preload("res://ui/screens/track_editor/spline_edit.gd")
const MIN_LEN := 20.0
const MAX_LEN := 80.0

var point_label: Label
var types: HBoxContainer
var tension_row: Control
var tension: HSlider
var delete_button: KitButton
var algos: HBoxContainer
var count_modes: HBoxContainer
var len_row: Control
var length: HSlider
var len_value: Label
var count_row: Control
var count: SpinBox
var seg_summary: Label


func _build() -> void:
	var col := W.section(self, Txt.Editor.POINT_TITLE, &"adjust_limit")
	point_label = Ui.label("", &"Muted")
	col.add_child(point_label)
	types = Ui.segmented(Txt.Editor.POINT_TYPES, 0, _on_type)
	for i in types.get_child_count():
		(types.get_child(i) as Control).tooltip_text = "%s (%s)" % [Txt.Editor.POINT_TYPES[i], Txt.Editor.POINT_TYPE_KEYS[i]]
	col.add_child(types)
	tension = W.slider(SplineEdit.MIN_TENSION, SplineEdit.MAX_TENSION, 0.01, _on_tension)
	tension_row = W.row(Txt.Editor.TENSION, tension)
	col.add_child(tension_row)
	delete_button = KitButton.make(Txt.Editor.DELETE_POINT, KitButton.Variant.DANGER, &"cross")
	delete_button.tooltip_text = Txt.Editor.DELETE_POINT + " (Suppr)"
	delete_button.pressed.connect(func() -> void: tools.trace.delete_selected())
	col.add_child(delete_button)
	var seg := W.section(self, Txt.Editor.SEGMENTATION_TITLE, &"deck")
	algos = Ui.segmented(Txt.Editor.ALGORITHMS, 1, _on_algo)
	for i in algos.get_child_count():
		(algos.get_child(i) as Control).tooltip_text = Txt.Editor.ALGORITHM_TOOLTIPS[i]
	seg.add_child(algos)
	count_modes = Ui.segmented(Txt.Editor.COUNT_MODES, 0, _on_count_mode)
	seg.add_child(count_modes)
	length = W.slider(MIN_LEN, MAX_LEN, 1.0, _on_length)
	len_value = Ui.label("", &"Stat", Look.FS_M)
	len_row = Ui.vbox(2)
	var top := Ui.hbox(8)
	top.add_child(Ui.label(Txt.Editor.SPACE_LENGTH, &"", Look.FS_M))
	top.add_child(Ui.spacer())
	top.add_child(len_value)
	len_row.add_child(top)
	len_row.add_child(length)
	seg.add_child(len_row)
	count = W.spin(TrackGeometry.MIN_SPACES, TrackGeometry.MAX_SPACES, 1.0, _on_count)
	count_row = W.row(Txt.Editor.SPACE_COUNT, count)
	seg.add_child(count_row)
	seg_summary = Ui.label("", &"Caption")
	seg.add_child(seg_summary)


func _sync() -> void:
	var spline := ed.doc.spline
	var i := clampi(st.point, 0, spline.point_count() - 1)
	var cp := spline.get_point(i)
	point_label.text = "Point %d / %d" % [i + 1, spline.point_count()]
	Ui.set_segment(types, int(cp.type))
	tension_row.visible = cp.type == TrackSpline.PointType.TENSION
	tension.set_value_no_signal(cp.tension)
	delete_button.set_disabled_reason(Txt.Editor.POINT_MIN_REASON if spline.point_count() <= TrackSpline.MIN_POINTS else "")
	var p := ed.doc.seg_params
	Ui.set_segment(algos, int(p.algorithm))
	var fixed := p.forced_space_count > 0
	Ui.set_segment(count_modes, 1 if fixed else 0)
	len_row.visible = not fixed
	count_row.visible = fixed
	length.set_value_no_signal(p.car_length)
	len_value.text = "%d" % int(round(p.car_length))
	count.set_value_no_signal(p.forced_space_count if fixed else st.space_count())
	seg_summary.text = Txt.Editor.summary(st.space_count(), ed.doc.corners.size(),
			SpaceEdit.sectors(ed.doc, st.space_count()).size())


func _on_type(i: int) -> void:
	if not syncing:
		tools.trace.set_type(i as TrackSpline.PointType)


func _on_tension(v: float) -> void:
	if edit(&"tension"):
		SplineEdit.set_tension(ed.doc.spline, st.point, v)
		ed.notify(TrackEditorDoc.GEOMETRY)


func _on_algo(i: int) -> void:
	if edit():
		ed.doc.seg_params.algorithm = i as TrackSegmenter.Algorithm
		ed.notify(TrackEditorDoc.GEOMETRY)


func _on_count_mode(i: int) -> void:
	if not edit():
		return
	var n := st.space_count()
	ed.doc.seg_params.forced_space_count = clampi(n, TrackGeometry.MIN_SPACES, TrackGeometry.MAX_SPACES) if i == 1 else 0
	ed.notify(TrackEditorDoc.GEOMETRY)


func _on_length(v: float) -> void:
	if edit(&"space_length"):
		ed.doc.seg_params.car_length = v
		ed.doc.seg_params.target_space_len = v
		len_value.text = "%d" % int(round(v))
		ed.notify(TrackEditorDoc.GEOMETRY)


func _on_count(v: float) -> void:
	if edit(&"space_count"):
		ed.doc.seg_params.forced_space_count = clampi(int(v), TrackGeometry.MIN_SPACES, TrackGeometry.MAX_SPACES)
		ed.notify(TrackEditorDoc.GEOMETRY)
