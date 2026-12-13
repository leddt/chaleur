extends Control
## Modal card chooser for Garage symbols (Salvage: cards of the discard pile;
## Reduce Stress: Stress cards of the hand). Picks 0..max cards.

signal decided(ids: Array)

const R := preload("res://ui/text/txt_race.gd")

var _hand: HandView
var _ok: KitButton
var _max := 1


## Opens the picker; returns the chosen ids, or null if cancelled.
static func pick(host: Node, title: String, hint: String, cards: Array, max_count: int) -> Variant:
	var modal: Control = load("res://presentation/race/card_picker.gd").new()
	modal.call(&"_build", title, hint, cards, max_count)
	host.get_tree().root.add_child(modal)
	return await modal.decided


func _build(title: String, hint: String, cards: Array, max_count: int) -> void:
	_max = max_count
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
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 12)
	panel.add_child(col)
	var heading := Label.new()
	heading.theme_type_variation = &"Title"
	heading.add_theme_font_size_override(&"font_size", Look.FS_XL)
	heading.text = title
	col.add_child(heading)
	var text := Label.new()
	text.text = hint
	text.add_theme_color_override(&"font_color", Look.TEXT_MUTED)
	col.add_child(text)
	_hand = HandView.new()
	_hand.layout = HandView.Layout.ROW
	_hand.custom_minimum_size = Vector2(clampf(cards.size() * 114.0, 340.0, 900.0), 176)
	_hand.max_selection = max_count
	col.add_child(_hand)
	_hand.set_cards(cards)
	_hand.selection_changed.connect(func(_ids: Array[String]) -> void: _sync())
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override(&"separation", 8)
	col.add_child(buttons)
	var cancel := KitButton.make(Txt.UI.CANCEL, KitButton.Variant.GHOST, &"", "Échap")
	cancel.pressed.connect(_finish.bind(null))
	buttons.add_child(cancel)
	_ok = KitButton.make("", KitButton.Variant.PRIMARY, &"check", "Entrée")
	_ok.pressed.connect(func() -> void: _finish(_hand.selected_ids()))
	buttons.add_child(_ok)
	_sync()


func _sync() -> void:
	_ok.text = R.picker_confirm(_hand.selected_ids().size())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_finish(null)
		get_viewport().set_input_as_handled()


func _finish(ids: Variant) -> void:
	decided.emit(ids)
	queue_free()
