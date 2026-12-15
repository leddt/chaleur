extends "res://ui/screens/common/screen_base.gd"
## "Comment jouer": every Txt help page (overview, round, the 9 steps, Heat,
## corners, slipstream, Garage) plus the glossary, with an illustration per
## page, a side index and previous / next (← / →). Param `page` = page id.

const HelpArt := preload("res://ui/screens/common/help_art.gd")
const GLOSSARY_ID := "glossary"
## Pages whose illustration is wide: drawn under the text.
const STACKED: Array[String] = ["round"]

var pages: Array[Dictionary] = []
var current := 0
var _nav: Array[KitButton] = []
var _eyebrow: Label
var _title: Label
var _text: RichTextLabel
var _art_box: CenterContainer
var _layout: BoxContainer
var _scroll: ScrollContainer
var _counter: Label
var _prev: KitButton
var _next: KitButton


func _build() -> void:
	set_header(Txt.UI.HOWTO_TITLE, Txt.UI.HOWTO_EYEBROW)
	music_song = &""
	pages = Txt.help_pages()
	pages.append({"id": GLOSSARY_ID, "title": Txt.UI.HOWTO_GLOSSARY, "body": _glossary_text()})
	var row := Ui.hbox(20)
	body.add_child(row)
	row.add_child(_index())
	row.add_child(_page_panel())
	var start := str(route_params().get("page", ""))
	show_page(maxi(page_index(start), 0))


## Index of a page id (-1 if unknown).
## Keyboard: "Suivant" has the focus when the screen opens.
func _entered() -> void:
	if _next != null and not _next.disabled:
		KitFx.focus_later(_next)


func page_index(id: String) -> int:
	for i in pages.size():
		if pages[i]["id"] == id:
			return i
	return -1


func show_page(i: int) -> void:
	current = clampi(i, 0, pages.size() - 1)
	var page := pages[current]
	var id := str(page["id"])
	_title.text = str(page["title"])
	_eyebrow.text = Txt.UI.howto_group(_group_of(current)).to_upper()
	_text.text = str(page["body"])
	_text.scroll_to_line(0)
	for c in _art_box.get_children():
		c.queue_free()
	_layout.vertical = id in STACKED
	var art := HelpArt.build(id)
	_art_box.add_child(art)
	_counter.text = "%d / %d" % [current + 1, pages.size()]
	_prev.set_disabled_reason("" if current > 0 else Txt.UI.HOWTO_FIRST)
	_next.set_disabled_reason("" if current < pages.size() - 1 else Txt.UI.HOWTO_LAST)
	for j in _nav.size():
		_nav[j].set_pressed_no_signal(j == current)
	_scroll.ensure_control_visible.call_deferred(_nav[current])
	art.modulate.a = 0.0
	create_tween().tween_property(art, ^"modulate:a", 1.0, Look.T_MED)


func _group_of(i: int) -> int:
	if i < 2:
		return 0
	if i < 2 + Txt.STEPS.size():
		return 1
	if pages[i]["id"] == GLOSSARY_ID:
		return 3
	return 2


func _index() -> Control:
	var panel := Ui.panel(&"Inset", 10)
	panel.custom_minimum_size = Vector2(250, 0)
	var scroll := ScrollContainer.new()
	_scroll = scroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var col := Ui.vbox(2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)
	var group := ButtonGroup.new()
	var last_group := -1
	for i in pages.size():
		var g := _group_of(i)
		if g != last_group:
			var head := Ui.label(Txt.UI.howto_group(g).to_upper(), &"Eyebrow")
			if last_group >= 0:
				head.custom_minimum_size = Vector2(0, 26)
				head.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			col.add_child(head)
			last_group = g
		var b := KitButton.make(str(pages[i]["title"]), KitButton.Variant.GHOST)
		b.toggle_mode = true
		b.button_group = group
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 30)
		b.add_theme_font_size_override(&"font_size", Look.FS_S)
		b.add_theme_constant_override(&"h_separation", 4)
		b.pressed.connect(show_page.bind(i))
		col.add_child(b)
		_nav.append(b)
	return panel


func _page_panel() -> Control:
	var panel := Ui.panel(&"", 26)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := Ui.vbox(14)
	panel.add_child(col)
	_eyebrow = Ui.label("", &"Eyebrow")
	col.add_child(_eyebrow)
	_title = Ui.label("", &"Title", Look.FS_XXL)
	col.add_child(_title)
	var row := BoxContainer.new()
	row.add_theme_constant_override(&"separation", 28)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(row)
	_layout = row
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = false
	_text.scroll_active = true
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.custom_minimum_size = Vector2(340, 0)
	_text.add_theme_font_size_override(&"normal_font_size", Look.FS_M)
	_text.add_theme_font_size_override(&"bold_font_size", Look.FS_M)
	row.add_child(_text)
	_art_box = CenterContainer.new()
	_art_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_art_box)
	var nav := Ui.hbox(10)
	col.add_child(nav)
	_prev = KitButton.make(Txt.UI.HOWTO_PREV, KitButton.Variant.SECONDARY, &"arrow_left", "←")
	_prev.pressed.connect(func() -> void: show_page(current - 1))
	nav.add_child(_prev)
	nav.add_child(Ui.spacer())
	_counter = Ui.label("", &"Muted", Look.FS_M)
	nav.add_child(_counter)
	nav.add_child(Ui.spacer())
	_next = KitButton.make(Txt.UI.HOWTO_NEXT, KitButton.Variant.PRIMARY, &"arrow_right", "→")
	_next.pressed.connect(func() -> void: show_page(current + 1))
	nav.add_child(_next)
	return panel


func _glossary_text() -> String:
	var lines: PackedStringArray = []
	for e: Dictionary in Txt.glossary():
		lines.append("[b][color=%s]%s[/color][/b] — %s" % [Palette.hex(Look.MUSTARD), e["term"], e["definition"]])
	return "\n".join(lines)
