extends RefCounted
## Small kit-styled builders for the editor inspectors (sections, labelled
## rows, spin boxes, sliders, colour buttons) and the read-only lock.

const Ui := preload("res://ui/screens/common/ui_bits.gd")


## A titled panel added to [param parent]; returns its content column.
static func section(parent: Control, title: String, icon_name: StringName = &"") -> VBoxContainer:
	var panel := Ui.panel(&"", 14)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := Ui.vbox(8)
	panel.add_child(col)
	col.add_child(Ui.section_title(title, icon_name))
	parent.add_child(panel)
	return col


## "Label ........ control" on one line.
static func row(text: String, control: Control) -> HBoxContainer:
	var r := Ui.hbox(8)
	var l := Ui.label(text, &"", Look.FS_M)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(l)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(control)
	return r


static func spin(lo: float, hi: float, step: float, on_change: Callable) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.rounded = step >= 1.0
	s.custom_minimum_size = Vector2(96, 0)
	s.select_all_on_focus = true
	s.value_changed.connect(on_change)
	release_on_submit(s.get_line_edit())
	return s


## Entrée in [param field] gives the keyboard back to the editor shortcuts.
static func release_on_submit(field: LineEdit) -> void:
	field.text_submitted.connect(func(_text: String) -> void: field.release_focus())


static func slider(lo: float, hi: float, step: float, on_change: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.custom_minimum_size = Vector2(150, 24)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value_changed.connect(on_change)
	return s


## Colour swatch; its popup keeps only the colour area, the sliders and the
## hex field (no English presets / recent colours / mode switch / sampler).
static func color_button(on_change: Callable, with_alpha: bool = false) -> ColorPickerButton:
	var b := ColorPickerButton.new()
	b.edit_alpha = with_alpha
	b.custom_minimum_size = Vector2(64, 30)
	b.color_changed.connect(on_change)
	var picker := b.get_picker()
	picker.presets_visible = false
	picker.can_add_swatches = false
	picker.color_modes_visible = false
	picker.sampler_visible = false
	picker.color_mode = ColorPicker.MODE_HSV
	picker.picker_shape = ColorPicker.SHAPE_HSV_RECTANGLE
	if &"edit_intensity" in picker:
		picker.set(&"edit_intensity", false)   # HDR intensity: meaningless for track colours
	# The picker sets its labels when it enters the tree: rename after that.
	b.get_popup().about_to_popup.connect(func() -> void: _frenchify.call_deferred(picker))
	return b


## The stock picker's only word ("Hex") in French.
static func _frenchify(node: Node) -> void:
	for child in node.get_children(true):
		if child is Label and (child as Label).text == "Hex":
			(child as Label).text = Txt.Editor.HEX_LABEL
		elif child is Button and (child as Button).text == "Hex":
			(child as Button).text = Txt.Editor.HEX_LABEL
		_frenchify(child)


static func switch(text: String, on_toggle: Callable) -> CheckButton:
	var c := CheckButton.new()
	c.text = text
	c.toggled.connect(on_toggle)
	return c


## Disables every input under [param root] (read-only built-in track).
static func lock(root: Node, locked: bool, reason: String) -> void:
	for child in root.get_children():
		if child.has_meta(&"never_lock"):
			continue
		if child is KitButton:
			var kb := child as KitButton
			# A chosen segment stays visible: inert instead of disabled.
			var inert := locked and kb.toggle_mode and kb.button_pressed
			kb.set_disabled_reason(reason if locked and not inert else "")
			kb.mouse_filter = Control.MOUSE_FILTER_IGNORE if inert else Control.MOUSE_FILTER_STOP
			if inert:
				kb.focus_mode = Control.FOCUS_NONE
		elif child is BaseButton:
			(child as BaseButton).disabled = locked
		elif child is SpinBox:
			(child as SpinBox).editable = not locked
		elif child is Range:
			(child as Range).editable = not locked
		elif child is LineEdit:
			(child as LineEdit).editable = not locked
		lock(child, locked, reason)
