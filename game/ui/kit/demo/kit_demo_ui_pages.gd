extends RefCounted
## Kit demo pages: theme controls ("Interface") and the icon sheet ("Icônes").


static func interface_page() -> Control:
	var root := _page()
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override(&"separation", 18)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(cols)
	cols.add_child(_typography())
	cols.add_child(_buttons_and_inputs())
	cols.add_child(_surfaces())
	return root


static func icons_page() -> Control:
	var root := _page()
	root.add_child(_title("Icônes", "Vectorielles, rendues à la taille exacte · teinte libre"))
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(panel)
	var grid := GridContainer.new()
	grid.columns = 9
	grid.add_theme_constant_override(&"h_separation", 10)
	grid.add_theme_constant_override(&"v_separation", 8)
	panel.add_child(grid)
	for icon_name: StringName in Icons.names():
		var cell := VBoxContainer.new()
		cell.custom_minimum_size = Vector2(118, 0)
		cell.add_theme_constant_override(&"separation", 2)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override(&"separation", 8)
		row.add_child(_icon(icon_name, 32, Look.TEXT))
		row.add_child(_icon(icon_name, 20, _tint_for(icon_name)))
		row.add_child(_icon(icon_name, 16, Look.TEXT_MUTED))
		cell.add_child(row)
		var label := Label.new()
		label.text = String(icon_name)
		label.theme_type_variation = &"Caption"
		label.add_theme_font_size_override(&"font_size", Look.FS_XS)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(label)
		grid.add_child(cell)
	return root


static func _typography() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 6)
	panel.add_child(col)
	col.add_child(_label("TYPOGRAPHIE", &"Eyebrow"))
	col.add_child(_label("Chaleur", &"BigNumber"))
	col.add_child(_label("Titre de section", &"Title"))
	col.add_child(_label("En-tête Archivo", &"Heading"))
	col.add_child(_label("Sous-titre Barlow", &"Subheading"))
	col.add_child(_label("Texte courant : prends l'aspiration derrière Léa.", &""))
	col.add_child(_label("Texte atténué pour les détails secondaires.", &"Muted"))
	col.add_child(_label("Légende · 16 px minimum lisible à 720p", &"Caption"))
	col.add_child(_label("+3", &"Stat"))
	var swatches := GridContainer.new()
	swatches.columns = 6
	swatches.add_theme_constant_override(&"h_separation", 6)
	swatches.add_theme_constant_override(&"v_separation", 6)
	col.add_child(_label("SÉMANTIQUE · JOUEURS", &"Eyebrow"))
	col.add_child(swatches)
	for c: Color in [Look.HEAT, Look.COOLDOWN, Look.STRESS, Look.WARNING, Look.SUCCESS, Look.DANGER]:
		swatches.add_child(_swatch(c))
	for i in Palette.player_color_count():
		swatches.add_child(_swatch(Palette.player_color(i)))
	var kerb := KitKerb.new()
	kerb.custom_minimum_size = Vector2(0, 10)
	col.add_child(kerb)
	return panel


static func _buttons_and_inputs() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 10)
	panel.add_child(col)
	col.add_child(_label("BOUTONS", &"Eyebrow"))
	col.add_child(KitButton.make("Valider le plan", KitButton.Variant.PRIMARY, &"check", "Entrée"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	row.add_child(KitButton.make("Secondaire", KitButton.Variant.SECONDARY, &"journal"))
	row.add_child(KitButton.make("Discret", KitButton.Variant.GHOST, &"help"))
	row.add_child(KitButton.make("Abandonner", KitButton.Variant.DANGER, &"flag"))
	col.add_child(row)
	var blocked := KitButton.make("Booster", KitButton.Variant.PRIMARY, &"boost", "B")
	blocked.set_disabled_reason(Txt.reason(&"boost_used"))
	col.add_child(blocked)
	col.add_child(_label("Désactivé : « %s »" % blocked.disabled_reason(), &"Caption"))
	col.add_child(_label("CHAMPS", &"Eyebrow"))
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "Nom du pilote"
	name_edit.text = "Léa"
	col.add_child(name_edit)
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 8)
	var laps := SpinBox.new()
	laps.min_value = 1
	laps.max_value = 6
	laps.value = 2
	laps.suffix = "tours"
	line.add_child(laps)
	var level := OptionButton.new()
	for item: String in ["Bot facile", "Bot moyen", "Bot expert"]:
		level.add_item(item)
	level.select(1)
	level.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(level)
	col.add_child(line)
	var check := CheckBox.new()
	check.text = "Module Garage"
	check.button_pressed = true
	col.add_child(check)
	var toggle := CheckButton.new()
	toggle.text = "Astuces contextuelles"
	toggle.button_pressed = true
	col.add_child(toggle)
	var slider := HSlider.new()
	slider.value = 70
	col.add_child(_label("Volume de la musique", &"Caption"))
	col.add_child(slider)
	var bar := ProgressBar.new()
	bar.value = 45
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 10)
	col.add_child(bar)
	return panel


static func _surfaces() -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override(&"separation", 12)
	for variant: StringName in [&"Raised", &"Inset", &"Glass"]:
		var p := PanelContainer.new()
		p.theme_type_variation = variant
		var v := VBoxContainer.new()
		v.add_child(_label(String(variant).to_upper(), &"Eyebrow"))
		v.add_child(_label("Surface « %s »" % variant, &""))
		p.add_child(v)
		col.add_child(p)
	col.add_child(_label("INFOBULLE", &"Eyebrow"))
	var tip := PanelContainer.new()
	tip.add_theme_stylebox_override(&"panel", Look.theme.get_stylebox(&"panel", &"TooltipPanel"))
	tip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tip.add_child(KitTooltip.build("Boost\nPaie 1 Chaleur : retourne des cartes jusqu'à une carte Vitesse."))
	col.add_child(tip)
	var tabs := TabBar.new()
	for t: String in ["Partie", "Audio", "Affichage"]:
		tabs.add_tab(t)
	col.add_child(tabs)
	var list := ItemList.new()
	for track: String in ["Limoilou", "Orsainville"]:
		list.add_item(track)
	list.select(0)
	list.auto_height = true
	col.add_child(list)
	return col


static func _page() -> VBoxContainer:
	var root := VBoxContainer.new()
	root.add_theme_constant_override(&"separation", 14)
	return root


static func _title(text: String, sub: String) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 0)
	box.add_child(_label(text, &"Title"))
	box.add_child(_label(sub, &"Caption"))
	return box


static func _label(text: String, variation: StringName) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func _swatch(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.custom_minimum_size = Vector2(36, 22)
	return r


static func _icon(icon_name: StringName, px: int, color: Color) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Icons.tex(icon_name, px, color)
	t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	t.custom_minimum_size = Vector2(px, 34)
	return t


static func _tint_for(icon_name: StringName) -> Color:
	match icon_name:
		&"heat", &"boost":
			return Look.HEAT
		&"cooldown":
			return Look.COOLDOWN
		&"stress", &"reduce_stress":
			return Look.STRESS
		&"adrenaline":
			return Look.ADRENALINE
		&"slipstream":
			return Look.SLIPSTREAM
		&"warning", &"flag", &"trophy":
			return Look.MUSTARD
		&"check":
			return Look.SUCCESS
		&"cross":
			return Look.DANGER
		_:
			return Look.INFO
