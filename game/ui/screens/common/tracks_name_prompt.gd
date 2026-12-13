extends Control
## Modal asking for a track name (KitModal look): a LineEdit checked live
## with TrackLibrary.name_error (French message under the field, OK disabled
## while invalid). Entrée confirms, Échap cancels.
##
## [codeblock]
## const NamePrompt := preload("res://ui/screens/common/tracks_name_prompt.gd")
## var new_name: String = await NamePrompt.ask(self, Txt.Tracks.RENAME_TITLE, info.name, info.id)
## if new_name != "": ...
## [/codeblock]

## The trimmed name, or "" when cancelled.
signal decided(text: String)

var edit: LineEdit
var ok_button: KitButton
var error_label: Label
var _except_id := ""
var _initial := ""
var _done := false


## Shows the prompt over [param host]'s window and awaits the name.
static func ask(host: Node, title: String, initial: String, except_id: String = "") -> String:
	var prompt := open(host, title, initial, except_id)
	return await prompt.decided


## Same without waiting (tests): returns the prompt.
static func open(host: Node, title: String, initial: String, except_id: String = "") -> Control:
	var prompt: Control = (load("res://ui/screens/common/tracks_name_prompt.gd") as GDScript).new()
	prompt.call(&"_build", title, initial, except_id)
	host.get_tree().root.add_child(prompt)
	return prompt


func _build(title: String, initial: String, except_id: String) -> void:
	_except_id = except_id
	_initial = initial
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
	panel.custom_minimum_size = Vector2(440, 0)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 12)
	panel.add_child(col)
	var heading := Label.new()
	heading.theme_type_variation = &"Title"
	heading.add_theme_font_size_override(&"font_size", Look.FS_XL)
	heading.text = title
	col.add_child(heading)
	edit = LineEdit.new()
	edit.text = initial
	edit.placeholder_text = Txt.Tracks.RENAME_PLACEHOLDER
	edit.max_length = TrackLibrary.MAX_NAME_LENGTH
	edit.select_all_on_focus = true
	edit.text_changed.connect(func(_t: String) -> void: _validate())
	edit.text_submitted.connect(func(_t: String) -> void: submit())
	col.add_child(edit)
	error_label = Label.new()
	error_label.add_theme_color_override(&"font_color", Look.WARNING)
	error_label.add_theme_font_size_override(&"font_size", Look.FS_S)
	error_label.custom_minimum_size = Vector2(0, 22)
	col.add_child(error_label)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override(&"separation", 10)
	col.add_child(buttons)
	var cancel := KitButton.make(Txt.UI.CANCEL, KitButton.Variant.GHOST, &"", "Échap")
	cancel.press_cue = &"ui_back"
	cancel.pressed.connect(_finish.bind(""))
	buttons.add_child(cancel)
	ok_button = KitButton.make(Txt.UI.CONFIRM, KitButton.Variant.PRIMARY, &"check", "Entrée")
	ok_button.pressed.connect(submit)
	buttons.add_child(ok_button)
	_validate()


## French error for the current text ("" when it can be used).
func current_error() -> String:
	var clean := edit.text.strip_edges()
	if clean == _initial.strip_edges() and _except_id != "":
		return ""
	var key := TrackLibrary.name_error(clean, _except_id)
	return Txt.Tracks.error(key) if key != "" else ""


## Entrée / OK: closes with the name when valid.
func submit() -> void:
	if current_error() == "":
		_finish(edit.text.strip_edges())


func _validate() -> void:
	var why := current_error()
	error_label.text = why
	ok_button.set_disabled_reason(why)


func _ready() -> void:
	edit.grab_focus.call_deferred()
	modulate.a = 0.0
	create_tween().tween_property(self, ^"modulate:a", 1.0, Look.T_MED)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_finish("")
		get_viewport().set_input_as_handled()


func _finish(text: String) -> void:
	if _done:
		return
	_done = true
	decided.emit(text)
	var tw := create_tween()
	tw.tween_property(self, ^"modulate:a", 0.0, Look.T_FAST)
	tw.tween_callback(queue_free)
