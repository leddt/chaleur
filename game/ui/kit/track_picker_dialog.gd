class_name TrackPickerDialog
extends Control
## Modal track chooser (KitModal look): a TrackPicker on the left, the
## selected track's large thumbnail, badge and stats on the right.
## Entrée / double click / « Choisir » picks, Échap cancels; typing letters
## filters the list (type-to-search).
##
## [codeblock]
## var id: String = await TrackPickerDialog.pick(self, current_id)
## if id == TrackPickerDialog.CREATE: Router.go(&"tracks")   # empty-state CTA
## elif id != "": model.set_track(id, ...)
## [/codeblock]

## Resolves with the chosen id, "" when cancelled, or [constant CREATE].
signal decided(track_id: String)

## Result when the player asked to create a track (empty « Mes circuits »).
const CREATE := "#create"

var picker: TrackPicker
var choose_button: KitButton
var _thumb: TrackThumb
var _name: Label
var _badge_slot: HBoxContainer
var _stats: Label
var _panel: PanelContainer
var _done := false


## Shows the dialog over [param host]'s window; awaits the answer.
## [param allow_create]: offer « Créer un circuit » when « Mes circuits » is empty.
static func pick(host: Node, current_id: String, allow_create: bool = true, playable_only: bool = true) -> String:
	var dialog := open(host, current_id, allow_create, playable_only)
	return await dialog.decided


## Same, without waiting (tests, screenshots): returns the dialog.
static func open(host: Node, current_id: String, allow_create: bool = true, playable_only: bool = true) -> TrackPickerDialog:
	var dialog := TrackPickerDialog.new()
	dialog._build(current_id, allow_create, playable_only)
	host.get_tree().root.add_child(dialog)
	return dialog


## Closes as if cancelled.
func close() -> void:
	_finish("")


func _build(current_id: String, allow_create: bool, playable_only: bool) -> void:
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
	center.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 14)
	_panel.add_child(col)
	var heading := Label.new()
	heading.theme_type_variation = &"Title"
	heading.add_theme_font_size_override(&"font_size", Look.FS_XL)
	heading.text = Txt.Tracks.PICKER_TITLE
	col.add_child(heading)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override(&"separation", 18)
	col.add_child(cols)
	picker = TrackPicker.new()
	picker.playable_only = playable_only
	picker.show_create = allow_create
	picker.type_to_search = true
	picker.custom_minimum_size = Vector2(430, 440)
	picker.track_selected.connect(func(_id: String) -> void: _show_selected())
	picker.track_activated.connect(func(id: String) -> void: _finish(id))
	picker.create_requested.connect(func() -> void: _finish(CREATE))
	cols.add_child(picker)
	cols.add_child(_detail())
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override(&"separation", 10)
	col.add_child(buttons)
	var cancel := KitButton.make(Txt.UI.CANCEL, KitButton.Variant.GHOST, &"", "Échap")
	cancel.press_cue = &"ui_back"
	cancel.pressed.connect(close)
	buttons.add_child(cancel)
	choose_button = KitButton.make(Txt.Tracks.PICKER_CHOOSE, KitButton.Variant.PRIMARY, &"check", "Entrée")
	choose_button.pressed.connect(func() -> void: _finish(picker.selected_id()))
	buttons.add_child(choose_button)
	picker.reload(current_id)
	_show_selected()


func _detail() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 10)
	col.custom_minimum_size = Vector2(300, 0)
	var well := PanelContainer.new()
	well.theme_type_variation = &"Inset"
	col.add_child(well)
	_thumb = TrackThumb.new()
	_thumb.custom_minimum_size = Vector2(300, 240)
	well.add_child(_thumb)
	_name = Label.new()
	_name.theme_type_variation = &"Heading"
	_name.add_theme_font_size_override(&"font_size", Look.FS_L)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name.custom_minimum_size = Vector2(300, 0)
	col.add_child(_name)
	_badge_slot = HBoxContainer.new()
	col.add_child(_badge_slot)
	_stats = Label.new()
	_stats.theme_type_variation = &"Muted"
	col.add_child(_stats)
	return col


func _show_selected() -> void:
	var info := picker.selected_info()
	for c in _badge_slot.get_children():
		c.queue_free()
	choose_button.set_disabled_reason("" if info != null else Txt.Tracks.PICKER_EMPTY)
	if info == null:
		_thumb.clear()
		_name.text = ""
		_stats.text = ""
		return
	_thumb.set_info(info)
	_name.text = info.name
	_badge_slot.add_child(TrackPicker.Row.kind_chip(info.is_builtin))
	_stats.text = Txt.Tracks.stats_line(info.space_count, info.corner_count, info.default_laps)


func _ready() -> void:
	modulate.a = 0.0
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, ^"modulate:a", 1.0, Look.T_MED)
	picker.focus_selection.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		KitFx.sfx(self, &"ui_back")
		close()
		get_viewport().set_input_as_handled()


func _finish(track_id: String) -> void:
	if _done:
		return
	_done = true
	decided.emit(track_id)
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(self, ^"modulate:a", 0.0, Look.T_FAST)
	tw.tween_callback(queue_free)
