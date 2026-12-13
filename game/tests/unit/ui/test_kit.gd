extends GutTest
## Kit components: behaviour that screens rely on.

const Data := preload("res://ui/kit/demo/kit_demo_data.gd")


func test_look_palette_and_player_colours() -> void:
	assert_eq(Palette.player_color_count(), 6)
	var semantic := [Look.HEAT, Look.COOLDOWN, Look.STRESS, Look.WARNING, Look.DANGER, Look.SUCCESS]
	for i in Palette.player_color_count():
		var c := Palette.player_color(i)
		for s: Color in semantic:
			var distance := Vector3(c.r - s.r, c.g - s.g, c.b - s.b).length()
			assert_gt(distance, 0.15, "seat %d too close to a semantic colour" % i)
		for j in range(i + 1, Palette.player_color_count()):
			assert_ne(c, Palette.player_color(j))
	assert_eq(Palette.player_color(6), Palette.player_color(0), "wraps")
	assert_true(Look.FS_XS >= 14, "minimum font size")
	assert_not_null(Look.theme)
	assert_true(Look.theme.has_stylebox(&"normal", &"PrimaryButton"))


func test_kit_button_disabled_reason() -> void:
	var b: KitButton = add_child_autofree(KitButton.make("Booster", KitButton.Variant.PRIMARY, &"boost", "B"))
	assert_eq(b.theme_type_variation, &"PrimaryButton")
	b.set_disabled_reason("Tu as déjà utilisé ton boost ce tour.")
	assert_true(b.disabled)
	assert_eq(b.tooltip_text, b.disabled_reason())
	b.set_disabled_reason("")
	assert_false(b.disabled)
	assert_not_null(b.shortcut, "hotkey bound")


func test_step_tracker_states() -> void:
	var t: StepTracker = add_child_autofree(StepTracker.new())
	t.set_plan_mode()
	assert_eq(t.step_status(0), "active")
	assert_eq(t.step_status(1), "active")
	assert_eq(t.step_status(2), "pending")
	t.set_steps([{"status": "done"}, {"status": "done"}, {"status": "active"}])
	t.set_step("SLIPSTREAM", "skipped", Txt.reason(&"no_car_ahead"))
	assert_eq(t.step_status(2), "active")
	assert_eq(t.step_status(5), "skipped")
	assert_eq(t.step_status(8), "pending")


func test_hand_selection_respects_max_and_disabled() -> void:
	var hand: HandView = add_child_autofree(HandView.new())
	hand.size = Vector2(800, 180)
	hand.set_cards(Data.hand())
	assert_eq(hand.card_ids().size(), 7)
	hand.max_selection = 2
	hand.set_disabled_ids(["h5"])
	watch_signals(hand)
	hand.toggle("h1")
	hand.toggle("h2")
	hand.toggle("h3")
	assert_eq(hand.selected_ids(), ["h1", "h2"] as Array[String], "max selection enforced")
	hand.toggle("h5")
	assert_false("h5" in hand.selected_ids(), "disabled card not selectable")
	hand.toggle("h1")
	assert_eq(hand.selected_ids(), ["h2"] as Array[String])
	assert_signal_emitted(hand, "selection_changed")
	hand.set_cards(Data.hand().slice(1))
	assert_eq(hand.selected_ids(), ["h2"] as Array[String], "selection kept across refresh")


func test_gear_shifter_options() -> void:
	var g: GearShifter = add_child_autofree(GearShifter.new())
	g.set_current(2)
	assert_true(g.is_allowed(4))
	assert_eq(g.cost_of(4), 1)
	g.set_options([{"gear": 1, "ok": true, "cost": 0}, {"gear": 4, "ok": false, "cost": 1, "reason": "need_heat"}])
	assert_false(g.is_allowed(4))
	assert_true(g.is_allowed(1))
	watch_signals(g)
	g._try_pick(4)
	assert_signal_not_emitted(g, "gear_selected")
	g._try_pick(1)
	assert_signal_emitted_with_parameters(g, "gear_selected", [1])
	assert_eq(g.selected_gear, 1)


func test_card_view_builds_every_catalog_card() -> void:
	for id: String in CardDb.all_ids():
		var face := CardDb.face(id)
		face["id"] = "x_" + id
		var cv: CardView = add_child_autofree(CardView.make(face, CardView.Size.L))
		assert_eq(cv.card_id(), "x_" + id)
		assert_ne(cv.tooltip_text, "", id)


func test_counter_badge_value() -> void:
	var c: CounterBadge = add_child_autofree(CounterBadge.make(&"heat", "Moteur", Look.HEAT))
	c.set_value(5)
	assert_eq(c.value, 5)


func test_checklist_row_states() -> void:
	var row: ChecklistRow = add_child_autofree(ChecklistRow.make(&"boost", "Boost", "Paie 1 Chaleur", "Booster"))
	assert_eq(row.state, &"available")
	row.set_state(&"disabled", Txt.reason(&"boost_used"))
	assert_eq(row.state, &"disabled")
	var mandatory: ChecklistRow = add_child_autofree(ChecklistRow.make(&"heat", "Payer", "", "Payer", true))
	assert_eq(mandatory.state, &"required")


func test_card_flip_and_hand_flights() -> void:
	var cv: CardView = add_child_autofree(CardView.make(Data.speed(3), CardView.Size.M, false))
	await cv.flip()
	assert_true(cv.face_up)
	var hand: HandView = add_child_autofree(HandView.new())
	hand.size = Vector2(800, 180)
	hand.set_cards(Data.hand())
	await hand.fly_out("h2", Vector2(10, 10))
	assert_eq(hand.card_ids().size(), 6)
	assert_false("h2" in hand.card_ids())
	await hand.fly_in(Data.speed(4, "h9"), Vector2(700, 10), true)
	assert_eq(hand.card_ids().back(), "h9")
	assert_true(hand.view_of("h9").face_up)


func test_modal_resolves_with_answer() -> void:
	var host: Control = add_child_autofree(Control.new())
	var answer := [null]
	var run := func() -> void: answer[0] = await KitModal.confirm(host, "Quitter ?", "", "Oui", "Non")
	run.call()
	await wait_physics_frames(2)
	var modal: KitModal = null
	for child in get_tree().root.get_children():
		if child is KitModal:
			modal = child
	assert_not_null(modal)
	modal._finish(true)
	await wait_physics_frames(2)
	assert_eq(answer[0], true)
