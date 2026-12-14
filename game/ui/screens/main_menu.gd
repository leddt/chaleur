extends Control
## Title screen (DESIGN §7): a live all-bot race in the background, the logo
## and the main choices. "Reprendre la course" appears when a race is saved.

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const AttractRace := preload("res://ui/screens/common/attract_race.gd")
const ScreenMusic := preload("res://ui/screens/common/screen_music.gd")
const MENU_WIDTH := 400.0

var attract: AttractRace
var title: KitFlameText
var tagline: KitChromeText
var buttons: Array[KitButton] = []
var _menu: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Look.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	attract = AttractRace.new()
	attract.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	attract.left_inset = MENU_WIDTH + 40.0
	add_child(attract)
	add_child(_shade())
	_build_menu()
	_build_footer()
	var music := get_node_or_null(^"/root/Music")
	if music != null:
		music.call(&"request", MusicCatalog.MAIN_THEME, &"menu")
	_intro.call_deferred()


func _shade() -> Control:
	var tex := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(Look.BG, 0.97))
	g.set_color(1, Color(Look.BG, 0.0))
	g.add_point(0.5, Color(Look.BG, 0.93))
	g.add_point(0.75, Color(Look.BG, 0.55))
	tex.gradient = g
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(1, 0)
	var shade := TextureRect.new()
	shade.texture = tex
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.anchor_bottom = 1.0
	shade.offset_right = MENU_WIDTH + 420.0
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dim := ColorRect.new()
	dim.color = Color(Look.BG, 0.22)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	root.add_child(shade)
	return root


func _build_menu() -> void:
	var margin := MarginContainer.new()
	margin.anchor_bottom = 1.0
	margin.offset_right = MENU_WIDTH + 64.0
	margin.add_theme_constant_override(&"margin_left", 64)
	margin.add_theme_constant_override(&"margin_top", 48)
	margin.add_theme_constant_override(&"margin_bottom", 40)
	add_child(margin)
	_menu = Ui.vbox(10)
	_menu.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(_menu)
	_menu.add_child(_logo())
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 22)
	_menu.add_child(gap)
	if Session.has_save():
		_add_resume()
	var first := buttons.is_empty()
	_add(Txt.UI.MENU_LOCAL, &"flag", _on_local, KitButton.Variant.PRIMARY if first else KitButton.Variant.SECONDARY)
	_add(Txt.UI.MENU_ONLINE, &"network", _on_online)
	_add(Txt.Tracks.MENU_TRACKS, &"corner", _on_tracks)
	_add(Txt.UI.MENU_HOW_TO, &"help", _on_how_to)
	_add(Txt.UI.MENU_SETTINGS, &"settings", _on_settings)
	_add(Txt.UI.MENU_QUIT, &"cross", _on_quit, KitButton.Variant.GHOST)
	for i in buttons.size():
		var b := buttons[i]
		b.focus_neighbor_top = b.get_path_to(buttons[posmod(i - 1, buttons.size())])
		b.focus_neighbor_bottom = b.get_path_to(buttons[(i + 1) % buttons.size()])


func _logo() -> Control:
	var box := Ui.vbox(6)
	title = KitFlameText.make(Txt.UI.APP_TITLE, 76, KitFlameText.Style.TITLE)
	title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(title)
	var kerb := KitKerb.new()
	kerb.custom_minimum_size = Vector2(MENU_WIDTH - 20.0, 10)
	kerb.scroll_speed = 28.0
	box.add_child(kerb)
	# Chrome tagline spanning the kerb's full width (as in v1).
	tagline = KitChromeText.spanning(Txt.UI.APP_TAGLINE, MENU_WIDTH - 20.0)
	tagline.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(tagline)
	return box


func _add_resume() -> void:
	var summary := Session.save_summary()
	var b := _add(Txt.UI.MENU_RESUME, &"play", _on_resume, KitButton.Variant.PRIMARY)
	var track_name := str(summary.get("track_name", ""))
	if track_name == "":
		track_name = Ui.track_name(str(summary.get("track_id", "")))
	var detail := Ui.label(Txt.UI.resume_detail(track_name, int(summary.get("round", 0)),
			summary.get("names", [])), &"Caption", Look.FS_S, Look.TEXT_MUTED)
	detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail.custom_minimum_size = Vector2(MENU_WIDTH - 20.0, 0)
	_menu.add_child(detail)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	_menu.add_child(gap)
	b.tooltip_text = detail.text


func _add(text: String, icon_name: StringName, cb: Callable, variant: KitButton.Variant = KitButton.Variant.SECONDARY) -> KitButton:
	var b := KitButton.make(text, variant, icon_name)
	b.custom_minimum_size = Vector2(MENU_WIDTH - 20.0, 52)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override(&"font_size", Look.FS_L)
	b.pressed.connect(cb)
	_menu.add_child(b)
	buttons.append(b)
	return b


func _build_footer() -> void:
	var hint := Ui.label(Txt.UI.MENU_FOOTER, &"Caption", Look.FS_XS, Look.TEXT_FAINT)
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = 64
	hint.offset_top = -34
	hint.offset_bottom = -14
	add_child(hint)


func _intro() -> void:
	if buttons.is_empty():
		return
	buttons[0].grab_focus()
	var i := 0
	for c in _menu.get_children():
		var ctrl := c as Control
		ctrl.modulate.a = 0.0
		var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.05 * i)
		tw.tween_property(ctrl, ^"modulate:a", 1.0, Look.T_SLOW)
		i += 1


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_quit()


func _on_resume() -> void:
	if not Session.resume():
		KitToast.show_on(self, Txt.reason(Session.last_error), &"danger")
		return
	Router.go(Session.entry_route())


func _on_local() -> void:
	Router.go(&"setup")


func _on_online() -> void:
	Router.go(&"lobby")


func _on_tracks() -> void:
	Router.go(&"tracks")


func _on_how_to() -> void:
	Router.go(&"how_to_play")


func _on_settings() -> void:
	Router.go(&"settings")


func _on_quit() -> void:
	var body := Txt.UI.QUIT_GAME_BODY if Session.has_save() else ""
	if await KitModal.confirm(self, Txt.UI.QUIT_GAME_TITLE, body, Txt.UI.MENU_QUIT, Txt.UI.CANCEL, true):
		ScreenMusic.quit_game()
