extends Control
## Race pause menu (menu button / Échap): Reprendre, Options, Quitter vers le
## menu (race kept in the save), Abandonner (save deleted, confirmed).
## Online ([param online] &"host" / &"client"): Reprendre, Retour au salon
## (host), Quitter la partie en ligne; no Options (the race goes on).
## It never pauses the scene tree: the screen holds the director instead.

signal chosen(choice: StringName)


## Opens the menu; returns &"resume", &"settings", &"quit" or &"abandon"
## (online: &"resume", &"lobby" or &"leave").
static func open(host: Node, can_save: bool, online: StringName = &"") -> StringName:
	var menu: Control = load("res://presentation/race/pause_menu.gd").new()
	menu.call(&"_build", can_save, online)
	host.get_tree().root.add_child(menu)
	return await menu.chosen


func _build(can_save: bool, online: StringName = &"") -> void:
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
	panel.custom_minimum_size = Vector2(380, 0)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 10)
	panel.add_child(col)
	var title := Label.new()
	title.theme_type_variation = &"Title"
	title.add_theme_font_size_override(&"font_size", Look.FS_XL)
	title.text = Txt.UI.PAUSE_TITLE
	col.add_child(title)
	var kerb := KitKerb.new()
	kerb.custom_minimum_size = Vector2(0, 5)
	col.add_child(kerb)
	var resume := _button(col, Txt.UI.PAUSE_RESUME, KitButton.Variant.PRIMARY, &"play", &"resume", "Entrée")
	resume.ready.connect(resume.grab_focus)
	if online != &"":
		if online == &"host":
			_button(col, Txt.Net.PAUSE_LOBBY, KitButton.Variant.SECONDARY, &"network", &"lobby")
		_button(col, Txt.Net.PAUSE_LEAVE, KitButton.Variant.DANGER, &"arrow_left", &"leave")
		_fade_in()
		return
	_button(col, Txt.UI.SETTINGS, KitButton.Variant.SECONDARY, &"settings", &"settings")
	_button(col, Txt.UI.PAUSE_QUIT, KitButton.Variant.SECONDARY, &"arrow_left", &"quit")
	if can_save:
		var note := Label.new()
		note.text = Txt.UI.QUIT_RACE_BODY
		note.theme_type_variation = &"Caption"
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size = Vector2(360, 0)
		col.add_child(note)
	_button(col, Txt.UI.PAUSE_ABANDON, KitButton.Variant.DANGER, &"cross", &"abandon")
	_fade_in()


func _fade_in() -> void:
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, ^"modulate:a", 1.0, Look.T_MED)


func _button(parent: Control, label: String, variant: KitButton.Variant, icon: StringName, choice: StringName,
		key: String = "") -> KitButton:
	var b := KitButton.make(label, variant, icon, key)
	b.pressed.connect(_pick.bind(choice))
	parent.add_child(b)
	return b


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_pick(&"resume")
		get_viewport().set_input_as_handled()


func _pick(choice: StringName) -> void:
	chosen.emit(choice)
	queue_free()
