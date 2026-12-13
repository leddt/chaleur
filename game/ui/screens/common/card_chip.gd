extends PanelContainer
## Compact card tag for rosters: upgrade colour band, French title and the
## card's symbol icons; tooltip = title + full rules (Txt). Empty slot when
## [member card] is {}.

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const BAND := Color("1f4e6b")

var card: Dictionary = {}


func _ready() -> void:
	custom_minimum_size = Vector2(0, 32)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(Look.RADIUS_S)
	sb.content_margin_left = 6
	sb.content_margin_right = 4
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	if card.is_empty():
		sb.bg_color = Color(Look.SURFACE_LO, 0.6)
		sb.set_border_width_all(1)
		sb.border_color = Look.LINE_SOFT
		sb.draw_center = true
		add_theme_stylebox_override(&"panel", sb)
		return
	sb.bg_color = Look.CARDBOARD
	sb.border_width_left = 5
	sb.border_color = BAND
	add_theme_stylebox_override(&"panel", sb)
	var row := Ui.hbox(4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var title := Ui.label(Txt.card_title(str(card.get("def", ""))), &"", Look.FS_XS, Look.TEXT_ON_LIGHT)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(title)
	tooltip_text = Txt.card_title(str(card.get("def", ""))) + "\n" + Txt.card_rules(card)


func _make_custom_tooltip(for_text: String) -> Object:
	return KitTooltip.build(for_text)
