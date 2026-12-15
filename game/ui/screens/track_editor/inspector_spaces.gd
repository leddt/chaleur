extends "res://ui/screens/track_editor/inspector_base.gd"
## Cases inspector: selected space → start line after it, corner (speed
## limit, sign side, sign nudge reset), kerbs on each side; space numbers.

var title: Label
var empty_hint: Label
var details: VBoxContainer
var start_button: KitButton
var corner_button: KitButton
var corner_box: VBoxContainer
var corner_title: Label
var limit: SpinBox
var sides: HBoxContainer
var reset_badge: KitButton
var kerb_inside: CheckButton
var kerb_outside: CheckButton
var numbers: CheckButton


func _build() -> void:
	var col := W.section(self, Txt.Editor.MODES[1], &"deck")
	title = Ui.label("", &"Heading", Look.FS_L)
	col.add_child(title)
	empty_hint = Ui.hint(Txt.Editor.NO_SPACE)
	col.add_child(empty_hint)
	details = Ui.vbox(8)
	col.add_child(details)
	start_button = KitButton.make(Txt.Editor.SET_START, KitButton.Variant.SECONDARY, &"flag")
	start_button.pressed.connect(func() -> void: tools.spaces.set_start_here())
	details.add_child(start_button)
	corner_button = KitButton.make(Txt.Editor.ADD_CORNER, KitButton.Variant.SECONDARY, &"corner")
	corner_button.pressed.connect(func() -> void: tools.spaces.toggle_corner(int(limit.value)))
	details.add_child(corner_button)
	corner_box = Ui.vbox(8)
	details.add_child(corner_box)
	corner_title = Ui.label("", &"Subheading")
	corner_box.add_child(corner_title)
	limit = W.spin(TrackValidator.MIN_CORNER_LIMIT, TrackValidator.MAX_CORNER_LIMIT, 1.0, _on_limit)
	limit.value = SpaceEdit.DEFAULT_LIMIT
	corner_box.add_child(W.row(Txt.Editor.CORNER_LIMIT, limit))
	sides = Ui.segmented(Txt.Editor.BADGE_SIDES, 1, _on_side)
	corner_box.add_child(W.row(Txt.Editor.BADGE_SIDE, sides))
	reset_badge = KitButton.make(Txt.Editor.RESET_BADGE, KitButton.Variant.GHOST, &"refresh")
	reset_badge.pressed.connect(_on_reset_badge)
	corner_box.add_child(reset_badge)
	# Compact: the whole Cases inspector fits a 720p window with a corner selected.
	details.add_child(HSeparator.new())
	details.add_child(Ui.label(Txt.Editor.KERBS_TITLE, &"Subheading"))
	var kerbs := Ui.hbox(4)
	details.add_child(kerbs)
	kerb_inside = W.switch(Txt.Editor.KERB_INSIDE, func(_on: bool) -> void: _on_kerb())
	kerb_outside = W.switch(Txt.Editor.KERB_OUTSIDE, func(_on: bool) -> void: _on_kerb())
	kerbs.add_child(kerb_inside)
	kerbs.add_child(kerb_outside)
	numbers = W.switch(Txt.Editor.SHOW_NUMBERS, func(on: bool) -> void:
		st.show_numbers = on
		st.selection_changed.emit())
	numbers.set_meta(&"never_lock", true)
	col.add_child(HSeparator.new())
	col.add_child(numbers)


func _sync() -> void:
	var n := st.space_count()
	var s := st.space
	var has := s >= 0 and s < n
	title.visible = has
	empty_hint.visible = not has
	details.visible = has
	numbers.set_pressed_no_signal(st.show_numbers)
	if not has:
		return
	title.text = Txt.Editor.SPACE_TITLE % SpaceEdit.display_number(ed.doc, n, s)
	var at_start := SpaceEdit.is_start_after(ed.doc, n, s)
	start_button.text = Txt.Editor.START_HERE if at_start else Txt.Editor.SET_START
	start_button.set_disabled_reason(Txt.Editor.START_HERE if at_start else "")
	var c := SpaceEdit.corner_at(ed.doc, s)
	corner_button.text = Txt.Editor.REMOVE_CORNER if c != null else Txt.Editor.ADD_CORNER
	corner_box.visible = c != null
	if c != null:
		var tc := st.model.corner(st.model.geom_to_play(s)) if st.model != null else null
		corner_title.text = Txt.Editor.CORNER_TITLE % (tc.number if tc != null else 0)
		limit.set_value_no_signal(c.limit)
		Ui.set_segment(sides, 1 if c.outside else 0)
		reset_badge.set_disabled_reason("" if c.badge_offset != Vector2.ZERO else Txt.Editor.BADGE_CENTERED)
	var k := SpaceEdit.kerb_at(ed.doc, s)
	kerb_inside.set_pressed_no_signal(k != null and k.inside)
	kerb_outside.set_pressed_no_signal(k != null and k.outside)


func _corner() -> TrackDocument.CornerSpec:
	return SpaceEdit.corner_at(ed.doc, st.space) if st.space >= 0 else null


func _on_limit(v: float) -> void:
	var c := _corner()
	if c != null and edit(&"corner_limit"):
		c.limit = int(v)
		ed.notify(TrackEditorDoc.GEOMETRY)


func _on_side(i: int) -> void:
	var c := _corner()
	if c != null and (i == 1) != c.outside and edit():
		SpaceEdit.flip_corner_side(c)
		ed.notify(TrackEditorDoc.GEOMETRY)


func _on_reset_badge() -> void:
	var c := _corner()
	if c != null and edit():
		c.badge_offset = Vector2.ZERO
		ed.notify(TrackEditorDoc.GEOMETRY)


func _on_kerb() -> void:
	if not syncing:
		tools.spaces.set_kerb(kerb_inside.button_pressed, kerb_outside.button_pressed)
