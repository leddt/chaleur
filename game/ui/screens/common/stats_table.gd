extends PanelContainer
## Results statistics: one column per driver (in finishing order), one row
## per stat (Session.stats()); the best value of each merit row is highlighted
## (neutral rows such as Adrénaline, which only comes from running last, are not).
## Labels and tooltips come from Txt.UI.stat_label / stat_hint.

const Ui := preload("res://ui/screens/common/ui_bits.gd")
## Shown rows, in order.
const KEYS: Array[String] = [
	"heat_paid", "spin_outs", "slipstreams", "boosts", "adrenaline", "max_speed", "cooldowns", "corners_clean",
]
## Rows where the smallest value is the best.
const LOWER_IS_BETTER: Array[String] = ["heat_paid", "spin_outs"]
## Rows whose best value is a merit (highlighted). Others are play style or
## catch-up (adrenaline: being last; cooldowns, boosts, slipstreams: choices).
const MERIT: Array[String] = ["heat_paid", "spin_outs", "max_speed", "corners_clean"]
const ICONS := {
	"heat_paid": &"heat", "spin_outs": &"warning", "slipstreams": &"slipstream", "boosts": &"boost",
	"adrenaline": &"adrenaline", "max_speed": &"fast_forward", "cooldowns": &"cooldown", "corners_clean": &"corner",
}

var _grid: GridContainer


func _init() -> void:
	var col := Ui.vbox(12)
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(col)
	col.add_child(Ui.section_title(Txt.UI.RESULTS_STATS, &"journal"))
	_grid = GridContainer.new()
	_grid.add_theme_constant_override(&"h_separation", 6)
	_grid.add_theme_constant_override(&"v_separation", 4)
	# Centred in the panel (wide screens leave room on both sides, not on the right).
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_grid.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	col.add_child(_grid)


## [param order] = player ids (columns); [param stats] = Session.stats().
func setup(order: Array[int], stats: Array[Dictionary]) -> void:
	for c in _grid.get_children():
		c.queue_free()
	_grid.columns = order.size() + 1
	_grid.add_child(Control.new())
	var narrow := order.size() > 4
	for p in order:
		var s := Session.seat(p)
		var chip := Ui.color_chip(s.name if s != null else "?", Palette.player_color(s.color_index) if s != null else Look.MUSTARD,
				Look.FS_XS if narrow else Look.FS_S)
		chip.custom_minimum_size = Vector2(70 if narrow else 92, 0)
		chip.get_child(0).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		chip.tooltip_text = s.name if s != null else ""
		_grid.add_child(chip)
	for i in KEYS.size():
		var key := KEYS[i]
		_grid.add_child(_row_label(key, i))
		var values: Array[int] = []
		for p in order:
			values.append(int(stats[p].get(key, 0)) if p < stats.size() else 0)
		var marks := highlights(key, values)
		for j in values.size():
			_grid.add_child(_cell(values[j], marks[j], i))


## Which cells of a row are highlighted as best: none on neutral rows or when
## every value is equal.
static func highlights(key: String, values: Array[int]) -> Array[bool]:
	var out: Array[bool] = []
	var on: bool = key in MERIT and not values.is_empty() and values.max() != values.min()
	var best: int = 0
	if on:
		best = values.min() if key in LOWER_IS_BETTER else values.max()
	for v in values:
		out.append(on and v == best)
	return out


func _row_label(key: String, i: int) -> Control:
	var p := _cell_panel(i)
	var row := Ui.hbox(8)
	row.add_child(Ui.icon(ICONS.get(key, &"info"), 18, Look.TEXT_MUTED))
	row.add_child(Ui.label(Txt.UI.stat_label(key), &"", Look.FS_M))
	p.add_child(row)
	p.tooltip_text = Txt.UI.stat_hint(key)
	p.custom_minimum_size = Vector2(210, 0)
	return p


func _cell(value: int, best: bool, i: int) -> Control:
	var p := _cell_panel(i)
	var l := Ui.label(str(value), &"Stat" if best else &"", Look.FS_L, Look.MUSTARD if best else Look.TEXT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


func _cell_panel(i: int) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Look.SURFACE_HI, 0.55) if i % 2 == 0 else Color(0, 0, 0, 0)
	sb.set_corner_radius_all(Look.RADIUS_S)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	p.add_theme_stylebox_override(&"panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


func _make_custom_tooltip(for_text: String) -> Object:
	return KitTooltip.build(for_text)
