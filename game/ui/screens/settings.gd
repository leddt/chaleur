extends "res://ui/screens/common/screen_base.gd"
## Options: volumes (live preview), animation speed, fullscreen, hints, relay
## server. Every change is applied and saved at once through `Settings`.

const ANIM_VALUES: Array[float] = [1.0, 1.6, 0.0]
const _PREVIEW := {&"Master": &"card_flip", &"Sfx": &"heat_pay"}

var sliders: Dictionary[StringName, HSlider] = {}
var anim_row: HBoxContainer
var fullscreen_toggle: CheckButton
var hints_toggle: CheckButton
var noray_edit: LineEdit
var _value_labels: Dictionary[StringName, Label] = {}
var _ambience_timer: SceneTreeTimer


func _build() -> void:
	set_header(Txt.UI.SETTINGS_TITLE, Txt.UI.SETTINGS_EYEBROW)
	music_song = &""  # opened from the race pause menu too: keep its song
	var cols := Ui.hbox(24)
	body.add_child(cols)
	cols.add_child(_audio_panel())
	var right := Ui.vbox(18)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	right.add_child(_display_panel())
	right.add_child(_game_panel())


func _entered() -> void:
	sliders[&"Master"].grab_focus()


func _exit_tree() -> void:
	_commit_noray()
	var sfx := get_node_or_null(^"/root/Sfx")
	if sfx != null and _ambience_timer != null:
		sfx.call(&"stop_ambience", 0.4)


func _audio_panel() -> Control:
	var panel := _panel(Txt.UI.SETTINGS_AUDIO, &"volume")
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col: VBoxContainer = panel.get_child(0)
	var labels := {
		&"Master": Txt.UI.SETTINGS_VOLUME_MASTER, &"Music": Txt.UI.SETTINGS_VOLUME_MUSIC,
		&"Sfx": Txt.UI.SETTINGS_VOLUME_SFX, &"Ui": Txt.UI.SETTINGS_VOLUME_UI,
		&"Ambience": Txt.UI.SETTINGS_VOLUME_AMBIENCE,
	}
	for bus: StringName in Settings.VOLUME_BUSES:
		col.add_child(_volume_row(bus, str(labels[bus])))
	col.add_child(Ui.hint(Txt.UI.SETTINGS_AUDIO_HINT, 380))
	return panel


func _volume_row(bus: StringName, text: String) -> Control:
	var box := Ui.vbox(2)
	var top := Ui.hbox(8)
	top.add_child(Ui.label(text, &"", Look.FS_M))
	top.add_child(Ui.spacer())
	var value := Ui.label("", &"Stat", Look.FS_M)
	top.add_child(value)
	box.add_child(top)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = Settings.get_volume(bus)
	slider.custom_minimum_size = Vector2(0, 28)
	slider.value_changed.connect(_on_volume.bind(bus))
	slider.drag_ended.connect(func(_changed: bool) -> void: _preview(bus))
	box.add_child(slider)
	sliders[bus] = slider
	_value_labels[bus] = value
	_show_value(bus, slider.value)
	return box


func _display_panel() -> Control:
	var panel := _panel(Txt.UI.SETTINGS_DISPLAY, &"eye")
	var col: VBoxContainer = panel.get_child(0)
	col.add_child(Ui.label(Txt.UI.SETTINGS_ANIM_SPEED, &"", Look.FS_M))
	var current := 0
	for i in ANIM_VALUES.size():
		if is_equal_approx(Settings.anim_speed, ANIM_VALUES[i]):
			current = i
	anim_row = Ui.segmented(ANIM_VALUES.map(func(v: float) -> String: return Txt.UI.anim_speed_label(v)), current,
			func(i: int) -> void: Settings.anim_speed = ANIM_VALUES[i],
			[&"play", &"fast_forward", &"check"])
	col.add_child(anim_row)
	col.add_child(Ui.hint(Txt.UI.SETTINGS_ANIM_HINT))
	fullscreen_toggle = _switch(Txt.UI.SETTINGS_FULLSCREEN, Settings.fullscreen,
			func(on: bool) -> void: Settings.fullscreen = on)
	col.add_child(fullscreen_toggle)
	return panel


func _game_panel() -> Control:
	var panel := _panel(Txt.UI.SETTINGS_GAME, &"help")
	var col: VBoxContainer = panel.get_child(0)
	hints_toggle = _switch(Txt.UI.SETTINGS_HINTS, Settings.show_hints,
			func(on: bool) -> void: Settings.show_hints = on)
	col.add_child(hints_toggle)
	col.add_child(Ui.hint(Txt.UI.SETTINGS_HINTS_HINT))
	col.add_child(HSeparator.new())
	col.add_child(Ui.section_title(Txt.UI.SETTINGS_NETWORK, &"network", Look.INFO))
	col.add_child(Ui.label(Txt.UI.SETTINGS_NORAY, &"", Look.FS_M))
	noray_edit = LineEdit.new()
	noray_edit.text = Settings.noray_server
	noray_edit.placeholder_text = Txt.UI.SETTINGS_NORAY_PLACEHOLDER
	noray_edit.text_submitted.connect(func(_t: String) -> void: _commit_noray())
	noray_edit.focus_exited.connect(_commit_noray)
	col.add_child(noray_edit)
	col.add_child(Ui.hint(Txt.UI.SETTINGS_NORAY_HINT))
	return panel


func _panel(title: String, icon_name: StringName) -> PanelContainer:
	var panel := Ui.panel(&"", 22)
	var col := Ui.vbox(12)
	panel.add_child(col)
	col.add_child(Ui.section_title(title, icon_name))
	return panel


func _switch(text: String, on: bool, cb: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.text = text
	b.button_pressed = on
	b.add_theme_font_size_override(&"font_size", Look.FS_M)
	b.toggled.connect(cb)
	return b


func _on_volume(value: float, bus: StringName) -> void:
	Settings.set_volume(bus, value)
	_show_value(bus, value)


func _show_value(bus: StringName, value: float) -> void:
	_value_labels[bus].text = "%d %%" % roundi(value * 100.0)


func _preview(bus: StringName) -> void:
	var sfx := get_node_or_null(^"/root/Sfx")
	if sfx == null:
		return
	if bus == &"Ambience":
		sfx.call(&"start_ambience", 0.3)
		_ambience_timer = get_tree().create_timer(2.5)
		_ambience_timer.timeout.connect(func() -> void: sfx.call(&"stop_ambience", 0.8))
	elif bus == &"Ui":
		sfx.call(&"play_ui", &"ui_confirm")
	elif _PREVIEW.has(bus):
		sfx.call(&"play", _PREVIEW[bus])


func _commit_noray() -> void:
	if noray_edit != null and is_instance_valid(noray_edit):
		Settings.noray_server = noray_edit.text
