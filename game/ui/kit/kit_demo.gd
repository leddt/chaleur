extends Control
## Kit demo: every theme control and kit component with mock data, one page
## per topic. Run the scene, or with [code]-- --shots=DIR[/code] to save one
## PNG per page into DIR and quit.

const UiPages := preload("res://ui/kit/demo/kit_demo_ui_pages.gd")
const GamePages := preload("res://ui/kit/demo/kit_demo_game_pages.gd")
const PAGES: Array[Array] = [
	["interface", "Interface"],
	["cartes", "Cartes"],
	["course", "Course"],
	["icones", "Icônes"],
	["superpositions", "Superpositions"],
	["dialogue", "Dialogue"],
]

var _content: MarginContainer
var _tabs: Array[KitButton] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(KitBackdrop.new())
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override(&"separation", 0)
	add_child(col)
	col.add_child(_header())
	_content = MarginContainer.new()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right", "top", "bottom"]:
		_content.add_theme_constant_override("margin_" + side, 20)
	col.add_child(_content)
	var shots := _shots_dir()
	if shots != "":
		_capture_all.call_deferred(shots)
	else:
		_show(0)


func _header() -> Control:
	var bar := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Look.INK, 0.9)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	bar.add_theme_stylebox_override(&"panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	bar.add_child(row)
	var logo := TextureRect.new()
	logo.texture = Icons.tex(&"heat", 28, Look.HEAT)
	logo.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(logo)
	var title := Label.new()
	title.text = "CHALEUR · KIT UI"
	title.theme_type_variation = &"Heading"
	row.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	for i in PAGES.size():
		var b := KitButton.make(PAGES[i][1], KitButton.Variant.GHOST)
		b.toggle_mode = true
		b.pressed.connect(_show.bind(i))
		row.add_child(b)
		_tabs.append(b)
	return bar


func _show(index: int) -> void:
	for child in _content.get_children():
		child.queue_free()
	KitToast.clear_all(self)
	for i in _tabs.size():
		_tabs[i].set_pressed_no_signal(i == index)
	var page := _build(String(PAGES[index][0]))
	_content.add_child(page)
	if PAGES[index][0] == "superpositions":
		KitToast.show_on(self, "Partie sauvegardée", &"success", 4.0)
		KitToast.show_on(self, Txt.reason(&"no_car_ahead"), &"warning", 4.0)
	elif PAGES[index][0] == "dialogue":
		KitModal.confirm(self, "Quitter la course ?",
			"La course en cours sera sauvegardée : tu pourras la reprendre depuis le menu.",
			"Quitter", "Continuer", true)


func _build(id: String) -> Control:
	match id:
		"interface":
			return UiPages.interface_page()
		"cartes":
			return GamePages.cards_page()
		"course":
			return GamePages.race_page()
		"icones":
			return UiPages.icons_page()
		"dialogue":
			return GamePages.race_page()
		_:
			return GamePages.overlay_page()


func _capture_all(dir: String) -> void:
	get_window().size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(dir)
	for i in PAGES.size():
		_show(i)
		await get_tree().create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		image.save_png(dir.path_join("%02d_%s.png" % [i + 1, PAGES[i][0]]))
	get_tree().quit()


func _shots_dir() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			return arg.trim_prefix("--shots=")
	return ""
