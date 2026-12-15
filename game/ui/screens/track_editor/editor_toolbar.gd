extends HBoxContainer
## Editor toolbar: the six modes (F1–F6), preview cars, undo / redo, recadrer.

const Ui := preload("res://ui/screens/common/ui_bits.gd")

signal mode_picked(mode: int)
signal undo_pressed
signal redo_pressed
signal fit_pressed
signal cars_toggled(on: bool)

var modes: HBoxContainer
var undo_button: KitButton
var redo_button: KitButton
var cars_button: KitButton


func _init() -> void:
	add_theme_constant_override(&"separation", 8)
	modes = Ui.segmented(Txt.Editor.MODES, 0, func(i: int) -> void: mode_picked.emit(i), Txt.Editor.MODE_ICONS)
	modes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in modes.get_child_count():
		var b := modes.get_child(i) as KitButton
		b.hotkey = Txt.Editor.MODE_KEYS[i]
		b.tooltip_text = Txt.Editor.hint(Txt.Editor.MODE_HINT_KEYS[i])
	add_child(modes)
	add_child(VSeparator.new())
	cars_button = KitButton.make("", KitButton.Variant.GHOST, &"car")
	cars_button.toggle_mode = true
	cars_button.button_pressed = true
	cars_button.tooltip_text = "%s\n%s" % [Txt.Editor.CARS, Txt.Editor.CARS_TOOLTIP]
	cars_button.toggled.connect(func(on: bool) -> void: cars_toggled.emit(on))
	add_child(cars_button)
	undo_button = _tool(Txt.Editor.UNDO, &"arrow_left", Txt.Editor.UNDO_TOOLTIP, undo_pressed)
	redo_button = _tool(Txt.Editor.REDO, &"arrow_right", Txt.Editor.REDO_TOOLTIP, redo_pressed)
	_tool(Txt.Editor.FIT, &"eye", Txt.Editor.FIT_TOOLTIP, fit_pressed)


func set_mode(mode: int) -> void:
	Ui.set_segment(modes, mode)


func refresh(ed: TrackEditorDoc) -> void:
	undo_button.set_disabled_reason("" if ed.can_undo() else Txt.Editor.NOTHING_TO_UNDO)
	redo_button.set_disabled_reason("" if ed.can_redo() else Txt.Editor.NOTHING_TO_REDO)


func _tool(text: String, icon_name: StringName, tip: String, sig: Signal) -> KitButton:
	var b := KitButton.make("", KitButton.Variant.GHOST, icon_name)
	b.tooltip_text = "%s\n%s" % [text, tip]
	b.pressed.connect(func() -> void: sig.emit())
	add_child(b)
	return b
