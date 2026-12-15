extends PanelContainer
## Plan forecast over the board (DESIGN §5.2): where the car would land and
## the corners on the way with their limit and estimated Heat cost /
## spin-out warning. Rows come from PlanSummary.corner_rows(preview_move).

const R := preload("res://ui/text/txt_race.gd")

var _title: Label
var _rows: VBoxContainer


func _init() -> void:
	theme_type_variation = &"Glass"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(250, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 4)
	add_child(col)
	_title = Label.new()
	_title.theme_type_variation = &"Eyebrow"
	_title.text = R.FORECAST_TITLE.to_upper()
	col.add_child(_title)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 2)
	col.add_child(_rows)
	visible = false


## Shows the forecast. [param rows]: PlanSummary.corner_rows or
## corner_range_rows (optional heat_low / spin_low: cost at the lowest
## Speed); [param range_text] e.g. "Vitesse 7 à 10"; [param uncertain] adds
## the Stress note; [param title] replaces "Prévision"; [param notes] extra
## muted lines (e.g. the Boost range).
func show_forecast(rows: Array[Dictionary], range_text: String, uncertain: bool, finish: bool,
		title: String = "", notes: Array[String] = []) -> void:
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	_title.text = (title if title != "" else R.FORECAST_TITLE).to_upper()
	if range_text != "":
		_line(range_text, Look.TEXT, &"gear")
	if rows.is_empty():
		_line(R.PLAN_NO_CORNER, Look.SUCCESS, &"check")
	for r in rows:
		var heat := int(r["heat"])
		var spin := bool(r["spin"])
		var heat_low := int(r.get("heat_low", heat))
		var spin_low := bool(r.get("spin_low", spin))
		var sure := spin_low or (not spin and heat_low >= heat)
		var color := Look.SUCCESS
		if spin:
			color = Look.DANGER if sure else Look.WARNING
		elif heat > 0:
			color = Look.HEAT if sure else Look.WARNING
		_line(R.corner_forecast(int(r["number"]), int(r["limit"]), heat, spin, heat_low, spin_low), color,
			&"warning" if spin else (&"heat" if heat > 0 else &"corner"))
	if finish:
		_line(R.FORECAST_FINISH, Look.MUSTARD, &"flag")
	for n in notes:
		_line(n, Look.TEXT_MUTED, &"info", Look.FS_XS)
	if uncertain:
		_line(R.FORECAST_STRESS_NOTE, Look.STRESS, &"stress", Look.FS_XS)
	visible = true


func _line(text_value: String, color: Color, icon: StringName, font_size: int = Look.FS_S) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	var tex := TextureRect.new()
	tex.texture = Icons.tex(icon, 16, color)
	tex.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(tex)
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color if color != Look.TEXT else Look.TEXT)
	row.add_child(label)
	_rows.add_child(row)
