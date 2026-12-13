extends "res://ui/screens/common/screen_base.gd"
## Online lobby placeholder (online play arrives in wave 3).


func _build() -> void:
	set_header(Txt.UI.MENU_ONLINE, Txt.UI.LOBBY_EYEBROW)
	music_context = &"lobby"
	var center := CenterContainer.new()
	body.add_child(center)
	var card := Ui.panel(&"Raised", 36)
	card.custom_minimum_size = Vector2(620, 0)
	center.add_child(card)
	var col := Ui.vbox(16)
	card.add_child(col)
	var top := Ui.hbox(18)
	top.add_child(Ui.icon(&"network", 64, Look.INFO))
	var titles := Ui.vbox(2)
	titles.add_child(Ui.label(Txt.UI.LOBBY_SOON_TITLE, &"Title", Look.FS_XXL))
	titles.add_child(Ui.label(Txt.UI.MENU_ONLINE_SOON, &"Subheading", Look.FS_L, Look.TEXT_MUTED))
	top.add_child(titles)
	col.add_child(top)
	var kerb := KitKerb.new()
	kerb.custom_minimum_size = Vector2(0, 6)
	kerb.color_a = Look.INFO
	col.add_child(kerb)
	for line: Array in Txt.UI.LOBBY_PLANNED:
		var row := Ui.hbox(12)
		row.add_child(Ui.icon(StringName(line[0]), 24, Look.MUSTARD))
		var text := Ui.hint(str(line[1]), 480)
		text.add_theme_color_override(&"font_color", Look.TEXT)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		col.add_child(row)
	col.add_child(Ui.hint(Txt.UI.LOBBY_MEANWHILE, 540))
	var actions := Ui.hbox(10)
	actions.alignment = BoxContainer.ALIGNMENT_END
	var local := KitButton.make(Txt.UI.MENU_LOCAL, KitButton.Variant.PRIMARY, &"flag", "Entrée")
	local.pressed.connect(func() -> void: Router.go(&"setup"))
	actions.add_child(local)
	col.add_child(actions)
	local.ready.connect(local.grab_focus)
