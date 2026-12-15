extends Control
## "?" help: the Txt rules page for the current step, in a themed modal with
## a page switcher (previous / next page). Échap or "Compris" closes it.

signal closed

const R := preload("res://ui/text/txt_race.gd")

var _pages: Array[Dictionary] = []
var _index := 0
var _title: Label
var _body: RichTextLabel


## Opens the help on [param page_id] over [param host]'s window; resolves when closed.
static func open(host: Node, page_id: String) -> void:
	var modal: Control = load("res://presentation/race/help_modal.gd").new()
	modal.call(&"_build", page_id)
	host.get_tree().root.add_child(modal)
	await modal.closed


func _build(page_id: String) -> void:
	_pages = Txt.help_pages()
	for i in _pages.size():
		if str(_pages[i]["id"]) == page_id:
			_index = i
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var scrim := ColorRect.new()
	scrim.color = Look.SCRIM
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(scrim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"ModalPanel"
	panel.custom_minimum_size = Vector2(640, 0)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 12)
	panel.add_child(col)
	var eyebrow := Label.new()
	eyebrow.theme_type_variation = &"Eyebrow"
	eyebrow.text = R.HELP_EYEBROW.to_upper()
	col.add_child(eyebrow)
	_title = Label.new()
	_title.theme_type_variation = &"Title"
	_title.add_theme_font_size_override(&"font_size", Look.FS_XL)
	col.add_child(_title)
	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.fit_content = true
	_body.custom_minimum_size = Vector2(620, 0)
	_body.add_theme_font_size_override(&"normal_font_size", Look.FS_M)
	_body.add_theme_font_size_override(&"bold_font_size", Look.FS_M)
	col.add_child(_body)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 8)
	col.add_child(buttons)
	var prev := KitButton.make(R.HELP_PREV, KitButton.Variant.GHOST, &"arrow_left", "←")
	prev.pressed.connect(func() -> void: _show(_index - 1))
	buttons.add_child(prev)
	var nxt := KitButton.make(R.HELP_NEXT, KitButton.Variant.GHOST, &"arrow_right", "→")
	nxt.pressed.connect(func() -> void: _show(_index + 1))
	buttons.add_child(nxt)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(spacer)
	var ok := KitButton.make(R.HELP_CLOSE, KitButton.Variant.PRIMARY, &"check", "Entrée")
	ok.pressed.connect(_close)
	buttons.add_child(ok)
	ok.ready.connect(ok.grab_focus)
	_show(_index)


func _show(i: int) -> void:
	_index = posmod(i, maxi(1, _pages.size()))
	if _pages.is_empty():
		return
	_title.text = str(_pages[_index]["title"])
	_body.text = str(_pages[_index]["body"])


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()


func _close() -> void:
	closed.emit()
	queue_free()
