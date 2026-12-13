extends Control
## « Enregistrer avant de quitter ? » (KitModal look, three answers): save
## and leave (Entrée, the safe default), leave without saving (destructive,
## never the default), keep editing (Échap). Used for Retour / Échap and for
## closing the window with unsaved changes.
##
## [codeblock]
## var answer: StringName = await LeaveModal.ask(self, title, body, save_block)
## match answer: LeaveModal.SAVE: ... LeaveModal.DISCARD: ... _: pass   # CANCEL
## [/codeblock]

signal decided(answer: StringName)

const SAVE := &"save"
const DISCARD := &"discard"
const CANCEL := &"cancel"

var save_button: KitButton
var discard_button: KitButton
var cancel_button: KitButton
var _done := false


## Shows the dialog over [param host]'s window and returns SAVE / DISCARD / CANCEL.
## [param save_block]: why saving is impossible now ("" = it is possible).
static func ask(host: Node, title: String, body: String, save_block: String = "") -> StringName:
	var modal := open(host, title, body, save_block)
	return await modal.decided


## Same without waiting (tests, screenshots).
static func open(host: Node, title: String, body: String, save_block: String = "") -> Control:
	var modal: Control = load("res://ui/screens/track_editor/leave_modal.gd").new()
	modal.call(&"_build", title, body, save_block)
	host.get_tree().root.add_child(modal)
	return modal


## Closes as if cancelled.
func close() -> void:
	_finish(CANCEL)


func _build(title: String, body: String, save_block: String) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 100
	var scrim := ColorRect.new()
	scrim.color = Look.SCRIM
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(scrim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"ModalPanel"
	panel.custom_minimum_size = Vector2(500, 0)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 14)
	panel.add_child(col)
	var heading := Label.new()
	heading.theme_type_variation = &"Title"
	heading.add_theme_font_size_override(&"font_size", Look.FS_XL)
	heading.text = title
	col.add_child(heading)
	var text := Label.new()
	text.text = body
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(500, 0)
	text.add_theme_color_override(&"font_color", Look.TEXT_MUTED)
	col.add_child(text)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override(&"separation", 10)
	col.add_child(buttons)
	cancel_button = KitButton.make(Txt.Editor.LEAVE_CANCEL, KitButton.Variant.GHOST, &"", "Échap")
	cancel_button.press_cue = &"ui_back"
	cancel_button.pressed.connect(_finish.bind(CANCEL))
	buttons.add_child(cancel_button)
	discard_button = KitButton.make(Txt.Editor.LEAVE_OK, KitButton.Variant.DANGER)
	discard_button.pressed.connect(_finish.bind(DISCARD))
	buttons.add_child(discard_button)
	save_button = KitButton.make(Txt.Editor.LEAVE_SAVE, KitButton.Variant.PRIMARY, &"check", "Entrée")
	save_button.pressed.connect(_finish.bind(SAVE))
	save_button.set_disabled_reason(save_block)
	buttons.add_child(save_button)
	var first := cancel_button if save_block != "" else save_button
	first.ready.connect(first.grab_focus)


func _ready() -> void:
	modulate.a = 0.0
	create_tween().tween_property(self, ^"modulate:a", 1.0, Look.T_MED)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		KitFx.sfx(self, &"ui_back")
		_finish(CANCEL)
		get_viewport().set_input_as_handled()


func _finish(answer: StringName) -> void:
	if _done:
		return
	_done = true
	decided.emit(answer)
	var tw := create_tween()
	tw.tween_property(self, ^"modulate:a", 0.0, Look.T_FAST)
	tw.tween_callback(queue_free)
