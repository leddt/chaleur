extends RefCounted
## Illustrations of the "Comment jouer" pages, built from kit components
## (cards, gear shifter, step tracker, checklist rows) and road diagrams.
## [method build] returns a Control for a help page id ("" ids → empty box).

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const HelpDiagram := preload("res://ui/screens/common/help_diagram.gd")
## Upgrade symbols in the Garage legend (mandatory ones first).
const SYMBOLS: Array[String] = [
	"plus", "heat", "scrap", "adjust_limit", "cooldown", "salvage", "reduce_stress", "refresh", "slipstream",
	"direct_play", "accelerate",
]


static func build(page_id: String) -> Control:
	var col := Ui.vbox(14)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_PASS
	match page_id:
		"overview":
			col.add_child(_cards(["speed_1", "speed_2", "speed_3", "speed_4", "heat", "stress"], CardView.Size.S))
			col.add_child(_counters())
		"round":
			col.add_child(_round())
		"step_SHIFT":
			col.add_child(_shifter())
		"step_PLAY":
			col.add_child(_cards(["speed_3", "stress", "speed_4"], CardView.Size.M, [0, 1, 2]))
		"step_REVEAL":
			col.add_child(_reveal())
			col.add_child(_diagram("move"))
		"step_ADRENALINE":
			col.add_child(_rows([[&"adrenaline", 0, Look.ADRENALINE], [&"cooldown", 1, Look.COOLDOWN]]))
		"step_REACT":
			col.add_child(_rows([[&"cooldown", 2, Look.COOLDOWN], [&"boost", 3, Look.BOOST]]))
		"step_SLIPSTREAM", "slipstream":
			col.add_child(_diagram("slipstream"))
		"step_CORNER", "corners":
			col.add_child(_diagram("corner"))
			col.add_child(_cards(["heat", "heat", "heat"], CardView.Size.S))
		"step_DISCARD":
			col.add_child(_discard())
		"step_REPLENISH":
			col.add_child(_cards(["speed_1", "speed_4", "speed_2", "heat", "speed_3", "stress", "speed_2"], CardView.Size.S))
		"heat":
			col.add_child(_counters())
			col.add_child(_cards(["heat", "heat", "speed_2"], CardView.Size.M, [], [0, 1]))
		"garage":
			col.add_child(_cards(["upg_44_wing", "upg_40_tyres", "upg_08_brakes"], CardView.Size.M))
			col.add_child(_symbol_legend())
		"glossary":
			col.add_child(_diagram("blocked"))
	if col.get_child_count() > 0:
		col.add_child(_caption(page_id))
	return col


static func _card(def: String, i: int) -> Dictionary:
	var face := CardDb.face(def) if CardDb.has(def) else {}
	face["id"] = "help_%s_%d" % [def, i]
	return face


static func _cards(defs: Array, size_id: CardView.Size, selected: Array = [], dimmed: Array = []) -> Control:
	var row := Ui.hbox(8 if size_id != CardView.Size.S else 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in defs.size():
		var v := CardView.make(_card(str(defs[i]), i), size_id)
		v.hover_lift = false
		v.selected = i in selected
		v.dim = i in dimmed
		row.add_child(v)
	return row


static func _counters() -> Control:
	var row := Ui.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var engine := CounterBadge.make(&"heat", Txt.UI.HOWTO_ART_ENGINE, Look.HEAT)
	engine.set_value(6, false)
	row.add_child(engine)
	var deck := CounterBadge.make(&"deck", Txt.UI.HOWTO_ART_DECK, Look.TEXT)
	deck.set_value(11, false)
	row.add_child(deck)
	var hand := CounterBadge.make(&"hand", Txt.UI.HOWTO_ART_HAND, Look.MUSTARD)
	hand.set_value(7, false)
	row.add_child(hand)
	return row


static func _round() -> Control:
	var col := Ui.vbox(12)
	var plan := StepTracker.new()
	plan.compact = true
	plan.set_round(4, 2, 3)
	plan.set_plan_mode()
	col.add_child(plan)
	var resolve := StepTracker.new()
	resolve.compact = true
	resolve.set_round(4, 2, 3)
	resolve.set_actor(Txt.UI.default_name(0), Palette.player_color(0))
	var states: Array = []
	for i in 9:
		if i < 4:
			states.append({"status": "done"})
		elif i == 4:
			states.append({"status": "active"})
		elif i == 5:
			states.append({"status": "skipped", "reason": Txt.step_skip_reason("SLIPSTREAM", "no_car_ahead")})
		else:
			states.append({"status": "pending"})
	resolve.set_steps(states)
	col.add_child(resolve)
	return col


static func _shifter() -> Control:
	var center := CenterContainer.new()
	var shifter := GearShifter.new()
	shifter.custom_minimum_size = Vector2(240, 200)
	shifter.set_current(2)
	shifter.set_options([
		{"gear": 1, "ok": true, "cost": 0}, {"gear": 2, "ok": true, "cost": 0},
		{"gear": 3, "ok": true, "cost": 0}, {"gear": 4, "ok": true, "cost": 1},
	])
	shifter.select(4, false)
	shifter.interactive = false
	center.add_child(shifter)
	return center


static func _reveal() -> Control:
	var row := Ui.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var a := CardView.make(_card("speed_3", 0), CardView.Size.S)
	var b := CardView.make(_card("stress", 1), CardView.Size.S)
	b.resolved_speed = 2
	for v: CardView in [a, b]:
		v.hover_lift = false
		row.add_child(v)
	var total := Ui.label("= 5", &"BigNumber", Look.FS_XXL, Look.MUSTARD)
	total.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(total)
	return row


static func _rows(items: Array) -> Control:
	var col := Ui.vbox(8)
	col.custom_minimum_size = Vector2(380, 0)
	for item: Array in items:
		var lines: Array = Txt.UI.HOWTO_ROWS[int(item[1])]
		var row := ChecklistRow.make(item[0], str(lines[0]), str(lines[1]), str(lines[2]), false, item[2])
		col.add_child(row)
	return col


## Icon legend of the upgrade symbols (name; mandatory ones flagged).
static func _symbol_legend() -> Control:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override(&"h_separation", 14)
	grid.add_theme_constant_override(&"v_separation", 4)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for kind: String in SYMBOLS:
		var item := Ui.hbox(6)
		var icon := TextureRect.new()
		icon.texture = Icons.tex(StringName(kind), 18, Palette.symbol_color(kind))
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		item.add_child(icon)
		item.add_child(Ui.label(Txt.UI.howto_symbol_label(Txt.symbol_name(kind), Txt.is_symbol_mandatory(kind)),
			&"Caption", Look.FS_S))
		item.tooltip_text = Txt.symbol_description(kind, 1)
		item.mouse_filter = Control.MOUSE_FILTER_PASS
		grid.add_child(item)
	return grid


static func _discard() -> Control:
	return _cards(["speed_1", "heat", "speed_4", "stress", "speed_2"], CardView.Size.S, [0], [1, 3])


static func _diagram(kind: String) -> Control:
	var d: Control = HelpDiagram.new()
	d.set(&"kind", kind)
	return d


static func _caption(page_id: String) -> Label:
	var l := Ui.hint(Txt.UI.howto_caption(page_id), 380)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l
