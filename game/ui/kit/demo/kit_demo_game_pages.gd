extends RefCounted
## Kit demo pages: cards ("Cartes"), race HUD ("Course") and overlays.

const Data := preload("res://ui/kit/demo/kit_demo_data.gd")


static func cards_page() -> Control:
	var root := VBoxContainer.new()
	root.add_theme_constant_override(&"separation", 12)
	root.add_child(_eyebrow("CARTES DE BASE · TAILLE M"))
	var basics := _row(10)
	for c: Dictionary in Data.basics():
		basics.add_child(CardView.make(c, CardView.Size.M))
	root.add_child(basics)
	root.add_child(_eyebrow("AMÉLIORATIONS · TAILLE L · DOS"))
	var ups := _row(12)
	var list := Data.upgrades()
	for i in [1, 2, 3, 6]:
		ups.add_child(CardView.make(list[i], CardView.Size.L))
	ups.add_child(CardView.make({}, CardView.Size.L, false))
	var states := VBoxContainer.new()
	states.add_theme_constant_override(&"separation", 6)
	states.add_child(_eyebrow("ÉTATS · TAILLE S"))
	var srow := _row(8)
	var sel := CardView.make(Data.speed(3), CardView.Size.S)
	sel.selected = true
	srow.add_child(_captioned(sel, "choisie"))
	var hi := CardView.make(Data.speed(2), CardView.Size.S)
	hi.highlighted = true
	srow.add_child(_captioned(hi, "en évidence"))
	var off := CardView.make(Data.heat(), CardView.Size.S)
	off.disabled = true
	srow.add_child(_captioned(off, "désactivée"))
	var glow := CardView.make(Data.speed(4), CardView.Size.S)
	glow.glow = Look.HEAT
	srow.add_child(_captioned(glow, "lueur"))
	states.add_child(srow)
	var srow2 := _row(8)
	var res := CardView.make(Data.stress(), CardView.Size.S)
	res.resolved_speed = 3
	srow2.add_child(_captioned(res, "Stress → 3"))
	var chosen := CardView.make(list[0], CardView.Size.S)
	chosen.chosen_speed = 3
	srow2.add_child(_captioned(chosen, "valeur 3"))
	var dim := CardView.make(Data.speed(1), CardView.Size.S)
	dim.dim = true
	srow2.add_child(_captioned(dim, "atténuée"))
	srow2.add_child(_captioned(CardView.make({}, CardView.Size.S, false), "face cachée"))
	states.add_child(srow2)
	ups.add_child(states)
	root.add_child(ups)
	return root


static func race_page() -> Control:
	var root := VBoxContainer.new()
	root.add_theme_constant_override(&"separation", 10)
	var tracker := StepTracker.new()
	tracker.set_round(4, 2, 3)
	tracker.set_actor("Léa", Palette.player_color(0))
	tracker.set_steps([
		{"status": "done"}, {"status": "done"}, {"status": "done"},
		{"status": "skipped", "reason": Txt.reason(&"not_last")},
		{"status": "active"}, {"status": "pending"}, {"status": "pending"},
		{"status": "pending"}, {"status": "pending"},
	])
	root.add_child(tracker)
	var body := HBoxContainer.new()
	body.add_theme_constant_override(&"separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	body.add_child(_standings())
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_theme_constant_override(&"separation", 8)
	body.add_child(center)
	center.add_child(_checklist())
	var cockpit := HBoxContainer.new()
	cockpit.add_theme_constant_override(&"separation", 12)
	cockpit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(cockpit)
	var shifter := GearShifter.new()
	shifter.set_current(2)
	shifter.set_options([
		{"gear": 1, "ok": true, "cost": 0}, {"gear": 2, "ok": true, "cost": 0},
		{"gear": 3, "ok": true, "cost": 0}, {"gear": 4, "ok": true, "cost": 1},
	])
	shifter.select(3, false)
	cockpit.add_child(shifter)
	var counters := VBoxContainer.new()
	counters.add_theme_constant_override(&"separation", 6)
	var engine := CounterBadge.make(&"heat", "Moteur", Look.HEAT)
	engine.set_value(4, false)
	counters.add_child(engine)
	var deck := CounterBadge.make(&"deck", "Pioche", Look.TEXT_MUTED)
	deck.set_value(11, false)
	counters.add_child(deck)
	var discard := CounterBadge.make(&"discard", "Défausse", Look.TEXT_MUTED)
	discard.set_value(3, false)
	counters.add_child(discard)
	cockpit.add_child(counters)
	var hand := HandView.new()
	hand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand.custom_minimum_size = Vector2(0, 176)
	hand.set_cards(Data.hand())
	hand.max_selection = 3
	hand.set_disabled_ids(["h5"], Txt.reason(&"heat_not_playable"))
	hand.set_selected(["h1", "h4"])
	cockpit.add_child(hand)
	var action := PanelContainer.new()
	action.custom_minimum_size = Vector2(250, 0)
	var acol := VBoxContainer.new()
	acol.add_theme_constant_override(&"separation", 6)
	action.add_child(acol)
	acol.add_child(_eyebrow("PLANIFICATION · RAPPORT 3"))
	var summary := Label.new()
	summary.text = "Rapport 2 → 3 · 3 cartes\nVitesse 7 + Stress ? (8 à 11)"
	acol.add_child(summary)
	var why := Label.new()
	why.text = Txt.reason(&"select_cards", {"left": 1})
	why.theme_type_variation = &"Caption"
	why.add_theme_color_override(&"font_color", Look.WARNING)
	acol.add_child(why)
	var go := KitButton.make("Valider", KitButton.Variant.PRIMARY, &"check", "Entrée")
	go.set_disabled_reason(why.text)
	go.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	acol.add_child(go)
	cockpit.add_child(action)
	return root


static func overlay_page() -> Control:
	var root := VBoxContainer.new()
	root.add_theme_constant_override(&"separation", 10)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 100)
	root.add_child(spacer)
	root.add_child(_eyebrow("PLANIFICATION · ÉTAPES 1-2 SIMULTANÉES"))
	var plan := StepTracker.new()
	plan.set_round(5, 2, 3)
	plan.set_plan_mode()
	root.add_child(plan)
	var compact := StepTracker.new()
	compact.set_round(5, 2, 3)
	compact.set_actor("Max", Palette.player_color(1))
	compact.set_steps([{"status": "done"}, {"status": "done"}, {"status": "done"}, {"status": "skipped"},
		{"status": "done"}, {"status": "active"}])
	compact.compact = true
	compact.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	root.add_child(compact)
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(center)
	var banner := KitBanner.preview("Tour de Léa", "1er à jouer · Manche 4", Palette.player_color(0))
	banner.custom_minimum_size = Vector2(1200, 110)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 24)
	col.add_child(banner)
	var spin := KitBanner.preview("Tête-à-queue !", "Virage 2 · +2 Stress, retour en 1re", Look.DANGER)
	spin.custom_minimum_size = Vector2(1200, 110)
	col.add_child(spin)
	center.add_child(col)
	return root


static func _standings() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 6)
	col.add_child(_eyebrow("CLASSEMENT"))
	var rows := [
		["Léa", 0, 1, 3, 4, 2, &"active", &"human"],
		["Max", 1, 2, 4, 2, 2, &"planned", &"bot"],
		["Zoé", 2, 3, 2, 6, 2, &"planned", &"network"],
		["Hugo", 4, 4, 1, 0, 1, &"waiting", &"human"],
	]
	for r: Array in rows:
		var b := PlayerBadge.new()
		b.set_player(r[0], Palette.player_color(r[1]), r[2])
		b.set_stats(r[3], r[4], r[5], 3)
		b.set_status(r[6])
		b.set_kind(r[7])
		b.active = r[6] == &"active"
		col.add_child(b)
	return col


static func _checklist() -> Control:
	var panel := PanelContainer.new()
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 6)
	panel.add_child(col)
	col.add_child(_eyebrow("RÉACTION · LÉA · VITESSE 7"))
	ChecklistRow.mandatory_text = Txt.Race.MANDATORY.to_upper()
	col.add_child(ChecklistRow.make(&"heat", "Payer 1 Chaleur (Aileron)", Txt.symbol_description("heat", 1), "Payer", true, Look.HEAT))
	col.add_child(ChecklistRow.make(&"cooldown", "Refroidir (2 restants)", "Remets une carte Chaleur de ta main au moteur.", "Refroidir", false, Look.COOLDOWN))
	var boost := ChecklistRow.make(&"boost", "Boost", "Paie 1 Chaleur : +1 carte Vitesse.", "Booster", false, Look.BOOST)
	boost.set_state(&"disabled", Txt.reason(&"boost_used"))
	col.add_child(boost)
	var adr := ChecklistRow.make(&"adrenaline", "Adrénaline +1", "Utilisée : +1 case.", "", false, Look.ADRENALINE)
	adr.set_state(&"done")
	col.add_child(adr)
	return panel


static func _eyebrow(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"Eyebrow"
	return l


static func _row(sep: int) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override(&"separation", sep)
	return r


static func _captioned(view: Control, caption: String) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 4)
	box.add_child(view)
	var l := Label.new()
	l.text = caption
	l.theme_type_variation = &"Caption"
	l.add_theme_font_size_override(&"font_size", Look.FS_XS)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	return box
