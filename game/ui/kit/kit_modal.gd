class_name KitModal
extends Control
## Themed modal dialog over a dimmed screen, with an await-able result.
## Replaces stock Godot dialogs (Échap = annuler, Entrée = confirmer).
##
## [codeblock]
## var ok: bool = await KitModal.confirm(self, "Quitter la course ?",
##     "La partie en cours sera sauvegardée.", "Quitter", "Continuer", true)
## await KitModal.inform(self, "Bloqué", "La case d'arrivée est pleine.")
## [/codeblock]

## Emitted once with the player's answer; the modal then frees itself.
signal decided(confirmed: bool)

var _panel: PanelContainer
var _done: bool = false


## Shows a confirm dialog on [param host]'s viewport and returns the answer.
## [param danger] styles the confirm button as destructive.
static func confirm(host: Node, title: String, body: String, ok_text: String = Txt.UI.CONFIRM,
		cancel_text: String = Txt.UI.CANCEL, danger: bool = false) -> bool:
	var modal := KitModal.new()
	modal._build(title, body, ok_text, cancel_text, danger)
	host.get_tree().root.add_child(modal)
	return await modal.decided


## Shows an information dialog with a single button; resolves when dismissed.
static func inform(host: Node, title: String, body: String, ok_text: String = Txt.UI.GOT_IT) -> void:
	var modal := KitModal.new()
	modal._build(title, body, ok_text, "", false)
	host.get_tree().root.add_child(modal)
	await modal.decided


## Closes the dialog at once, as if cancelled (its owner screen is leaving).
func close() -> void:
	if not _done:
		_done = true
		decided.emit(false)
	queue_free()


## Information dialog inside [param parent] (freed with it); does not wait.
static func inform_in(parent: Node, title: String, body: String, ok_text: String = Txt.UI.GOT_IT) -> KitModal:
	var modal := KitModal.new()
	modal._build(title, body, ok_text, "", false)
	parent.add_child(modal)
	return modal


func _build(title: String, body: String, ok_text: String, cancel_text: String, danger: bool) -> void:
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
	_panel = PanelContainer.new()
	_panel.theme_type_variation = &"ModalPanel"
	_panel.custom_minimum_size = Vector2(440, 0)
	center.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 14)
	_panel.add_child(col)
	var heading := Label.new()
	heading.theme_type_variation = &"Title"
	heading.add_theme_font_size_override(&"font_size", Look.FS_XL)
	heading.text = title
	col.add_child(heading)
	var text := Label.new()
	text.text = body
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(440, 0)
	text.add_theme_color_override(&"font_color", Look.TEXT_MUTED)
	text.visible = body != ""
	col.add_child(text)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override(&"separation", 10)
	col.add_child(buttons)
	if cancel_text != "":
		var cancel := KitButton.make(cancel_text, KitButton.Variant.GHOST, &"", "Échap")
		cancel.press_cue = &"ui_back"
		cancel.pressed.connect(_finish.bind(false))
		buttons.add_child(cancel)
	var ok_variant := KitButton.Variant.DANGER if danger else KitButton.Variant.PRIMARY
	var ok := KitButton.make(ok_text, ok_variant, &"", "Entrée")
	ok.pressed.connect(_finish.bind(true))
	buttons.add_child(ok)
	ok.ready.connect(ok.grab_focus)


func _ready() -> void:
	modulate.a = 0.0
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2.ONE * 0.94
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, ^"modulate:a", 1.0, Look.T_MED)
	tw.tween_property(_panel, ^"scale", Vector2.ONE, Look.T_MED)
	_panel.resized.connect(func() -> void: _panel.pivot_offset = _panel.size * 0.5)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		KitFx.sfx(self, &"ui_back")
		_finish(false)
		get_viewport().set_input_as_handled()


func _finish(confirmed: bool) -> void:
	if _done:
		return
	_done = true
	decided.emit(confirmed)
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(self, ^"modulate:a", 0.0, Look.T_FAST)
	tw.tween_callback(queue_free)
