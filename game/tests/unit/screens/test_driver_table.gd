extends GutTest
## The driver table shared by the local setup and the online lobby
## (driver_table.gd / driver_row.gd, DESIGN §17): columns, inputs vs plain
## text per edit flag, row reuse, signals, « toi » highlight, flat rows; and
## the local setup screen driven through it.

const DriverTable := preload("res://ui/screens/common/driver_table.gd")
const DriverRow := preload("res://ui/screens/common/driver_row.gd")
const Cells := preload("res://ui/screens/common/driver_cells.gd")
const SetupModel := preload("res://ui/screens/common/setup_model.gd")
const SetupScene := preload("res://ui/screens/setup.tscn")


func _table(kinds: Array[String], state: bool, actions: bool) -> DriverTable:
	var t := DriverTable.new()
	t.build(kinds, state, actions)
	add_child_autofree(t)
	return t


func _row(d: Dictionary) -> Dictionary:
	var base := {"name": "Léa", "color_index": 0, "kind": "human", "bot_level": 1, "handicap": 0}
	base.merge(d, true)
	return base


func test_inputs_follow_edit_flags() -> void:
	var t := _table([] as Array[String], true, false)
	var rows: Array[Dictionary] = [
		_row({"edit_name": true, "edit_color": true, "edit_handicap": true, "me": true, "tag": "toi"}),
		_row({"name": "Max", "kind": "bot", "bot_level": 2, "handicap": 1, "state": "ready"}),
		_row({"name": "", "kind": "open", "state": "waiting"}),
	]
	t.show_rows(rows)
	assert_eq(t.row_count(), 3)
	var me := t.row(0)
	assert_true(me.name_edit.visible)
	assert_false(me.name_label.visible)
	assert_eq(me.name_edit.text, "Léa")
	assert_false(me.swatch.disabled)
	assert_true(me.handicap_option.visible)
	var bot := t.row(1)
	assert_false(bot.name_edit.visible, "read-only: plain text, no input box")
	assert_eq(bot.name_label.text, "Max")
	assert_false(bot.level_option.visible)
	assert_false(bot.kind_button.visible)
	assert_true(bot.swatch.disabled)
	assert_eq(bot.data["state"], "ready")
	assert_true(t.row(2).swatch.disabled, "an open place has no colour to pick")


func test_rows_are_reused_and_signals_forwarded() -> void:
	var t := _table(["human", "bot"] as Array[String], false, true)
	var got: Array = []
	t.add_pressed.connect(func(k: String) -> void: got.append(["add", k]))
	t.level_picked.connect(func(i: int, v: int) -> void: got.append(["level", i, v]))
	t.remove_pressed.connect(func(i: int) -> void: got.append(["remove", i]))
	t.kick_pressed.connect(func(i: int) -> void: got.append(["kick", i]))
	t.name_edited.connect(func(i: int, s: String) -> void: got.append(["name", i, s]))
	var rows: Array[Dictionary] = [_row({"edit_name": true, "action": "remove"}),
			_row({"name": "Max", "kind": "bot", "edit_level": true, "action": "kick"})]
	t.show_rows(rows)
	var first := t.row(0)
	t.show_rows(rows)
	assert_same(t.row(0), first, "rows are reused")
	t.add_buttons["bot"].pressed.emit()
	t.row(1).level_option.item_selected.emit(0)
	t.row(0).action_button.pressed.emit()
	t.row(1).action_button.pressed.emit()
	t.row(0).name_edit.text_changed.emit("Zoé")
	assert_eq(got, [["add", "bot"], ["level", 1, 0], ["remove", 0], ["kick", 1], ["name", 0, "Zoé"]])
	t.show_rows(rows.slice(0, 1), "complet")
	assert_eq(t.row_count(), 1)
	assert_eq(t.add_buttons["human"].disabled_reason(), "complet")


func test_flat_rows_and_me_highlight() -> void:
	var t := _table([] as Array[String], false, true)
	t.show_rows([_row({"me": true}), _row({"name": "Max"})] as Array[Dictionary])
	for i in 2:
		var sb := t.row(i).get_theme_stylebox(&"panel") as StyleBoxFlat
		assert_eq(sb.corner_radius_top_left, 0, "no card: square, flat")
		assert_eq(sb.shadow_size, 0)
		assert_eq(sb.border_width_left + sb.border_width_top + sb.border_width_right, 0, "only a divider below")
		assert_eq(sb.border_width_bottom, 1)
	assert_gt((t.row(0).get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color.a, 0.0, "« toi »: light tint")
	assert_eq((t.row(1).get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color.a, 0.0)


func test_model_rows_and_typed_add() -> void:
	var m := SetupModel.new()
	m.load_seats([{"name": "Léa", "kind": "human"}])
	assert_true(m.add_seat("human"))
	assert_eq(m.seats[1]["kind"], "human", "« Ajouter : Humain »")
	assert_true(m.add_seat("bot"))
	assert_eq(m.seats[2]["kind"], "bot")
	var rows := m.rows()
	assert_true(rows[0]["edit_name"] and rows[0]["edit_kind"] and rows[0]["edit_handicap"])
	assert_eq(rows[0]["action"], "remove")
	m.remove_seat(2)
	m.remove_seat(1)
	assert_eq(m.rows()[0]["action_block"], Txt.UI.SETUP_LAST_SEAT)


func test_setup_screen_through_the_table() -> void:
	Settings.last_seats = []
	var screen: Node = SetupScene.instantiate()
	add_child_autofree(screen)
	await wait_physics_frames(2)
	var model: SetupModel = screen.model
	var table: DriverTable = screen.table
	assert_eq(table.row_count(), model.seats.size())
	assert_false(table.show_state, "no online state column locally")
	table.add_buttons["human"].pressed.emit()
	assert_eq(model.seats[-1]["kind"], "human")
	var last := table.row(table.row_count() - 1)
	last.kind_button.pressed.emit()
	assert_eq(model.seats[-1]["kind"], "bot")
	last.handicap_option.item_selected.emit(2)
	assert_eq(int(model.seats[-1]["handicap"]), 2)
	var before := int(model.seats[0]["color_index"])
	table.row(0).swatch.pressed.emit()
	assert_ne(int(model.seats[0]["color_index"]), before)
	screen.course.advanced_box.toggled.emit(true)
	assert_true(model.pool_advanced)
	var n := model.seats.size()
	last.action_button.pressed.emit()
	assert_eq(model.seats.size(), n - 1)
	Settings.last_seats = []


## Each column head starts where its cells start, local / host / client, at
## 1280×720 and on a very wide window: only the name column stretches.
func test_heads_line_up_with_cells() -> void:
	var setups := {
		"local": [["human", "bot"] as Array[String], false, true],
		"host": [["human", "bot", "remote"] as Array[String], true, true],
		"client": [[] as Array[String], true, false],
	}
	var rows: Array[Dictionary] = [
		_row({"me": true, "tag": "toi", "edit_name": true, "edit_color": true, "edit_kind": true,
				"edit_handicap": true, "state": "ready", "action": "remove"}),
		_row({"name": "Bartholomeuxxx", "kind": "bot", "bot_level": 2, "edit_level": true, "state": "ready", "action": "remove"}),
		_row({"name": "Jean-Christophe", "kind": "remote", "tag": "hôte", "state": "not_ready", "action": "kick"}),
		_row({"name": "", "kind": "open", "state": "waiting", "action": "remove"}),
	]
	for mode: String in setups:
		var spec: Array = setups[mode]
		for width: float in [772.0, 1700.0]:
			var t := _table(spec[0], spec[1], spec[2])
			t.size = Vector2(width, 400)
			t.show_rows(rows)
			await wait_physics_frames(3)
			assert_eq(t.size.x, width, "%s: the table keeps its width" % mode)
			for key: String in t.heads:
				var head := t.heads[key] as Control
				for i in rows.size():
					var cell := t.row(i).cells[key] as Control
					assert_true(cell.is_visible_in_tree(), "%s %s" % [mode, key])
					assert_almost_eq(cell.global_position.x, head.global_position.x, 0.5,
							"%s @%d: « %s » over row %d" % [mode, width, key, i])
					if key != "name":
						assert_almost_eq(cell.size.x, head.size.x, 0.5, "%s @%d: %s width" % [mode, width, key])
			assert_eq(t.row(0).cells["state"].visible, spec[1], "%s: « État » only online" % mode)
			t.queue_free()


func test_enter_commits_the_name_once_and_levels_only_for_computers() -> void:
	var t := _table([] as Array[String], false, true)
	t.show_rows([_row({"edit_name": true, "action": "remove"}),
			_row({"name": "Max", "kind": "bot", "action": ""})] as Array[Dictionary])
	var got: Array = []
	t.name_committed.connect(func(i: int, s: String) -> void: got.append([i, s]))
	await wait_physics_frames(1)
	var edit := t.row(0).name_edit
	edit.grab_focus()
	edit.text = "Zoé"
	edit.text_submitted.emit("Zoé")   # also releases the focus (focus_exited)
	await wait_physics_frames(1)
	assert_eq(got, [[0, "Zoé"]], "one commit for Enter + focus loss")
	edit.grab_focus()
	edit.release_focus()
	assert_eq(got.size(), 1, "unchanged text: no new commit")
	assert_eq(t.row(0)._level_text.text, "", "a human has no level (not « Sur cet appareil »)")
	assert_eq(t.row(1)._level_text.text, Txt.UI.bot_level_name(1))
	# Rows are reused: a row whose action comes back is focusable again.
	assert_eq(t.row(1).action_button.focus_mode, Control.FOCUS_NONE)
	t.show_rows([_row({"action": "remove"}), _row({"name": "Max", "kind": "bot", "action": "remove"})] as Array[Dictionary])
	assert_eq(t.row(1).action_button.focus_mode, Control.FOCUS_ALL)
	t.show_rows([_row({"action": "remove", "action_block": "non"}), _row({"name": "Max", "kind": "bot"})] as Array[Dictionary])
	assert_eq(t.row(0).action_button.focus_mode, Control.FOCUS_NONE, "a blocked action is skipped by Tab")
