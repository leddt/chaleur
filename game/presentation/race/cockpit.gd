extends PanelContainer
## Bottom cockpit (~200 px, DESIGN §5.4): gear shifter + Engine / Deck /
## Discard counters on the left, the hand in the centre (with an owner tag and
## the hot-seat cover), the action panel slot on the right.

signal cover_pressed

const R := preload("res://ui/text/txt_race.gd")
const HEIGHT := 200.0
const ACTION_WIDTH := 372.0

var shifter: GearShifter
var engine_badge: CounterBadge
var deck_badge: CounterBadge
var discard_badge: CounterBadge
var hand: HandView
var hand_area: Control
var action_slot: Control
var _owner_tag: PanelContainer
var _owner_dot: ColorRect
var _owner_label: Label
var _cover: Button
var _empty_label: Label


func _init() -> void:
	custom_minimum_size = Vector2(0, HEIGHT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Look.SURFACE_LO, 0.98)
	sb.border_width_top = 2
	sb.border_color = Look.LINE_SOFT
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 10
	add_theme_stylebox_override(&"panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	add_child(row)
	shifter = GearShifter.new()
	shifter.interactive = false
	shifter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(shifter)
	clear_shift_costs()
	var counters := VBoxContainer.new()
	counters.add_theme_constant_override(&"separation", 4)
	counters.custom_minimum_size = Vector2(104, 0)
	counters.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(counters)
	engine_badge = _counter(counters, &"heat", R.ENGINE, Look.HEAT, R.TIP_ENGINE)
	deck_badge = _counter(counters, &"deck", R.DECK, Look.INFO, R.TIP_DECK)
	discard_badge = _counter(counters, &"discard", R.DISCARD_PILE, Look.TEXT_MUTED, R.TIP_DISCARD)
	hand_area = Control.new()
	hand_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_area.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(hand_area)
	hand = HandView.new()
	hand.layout = HandView.Layout.ROW
	hand.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hand.offset_top = 6
	hand_area.add_child(hand)
	_empty_label = Label.new()
	_empty_label.theme_type_variation = &"Muted"
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_empty_label.visible = false
	hand_area.add_child(_empty_label)
	_cover = Button.new()
	_cover.theme_type_variation = &"SecondaryButton"
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.offset_top = 10
	_cover.offset_bottom = -4
	_cover.icon = Icons.tex(&"eye", 28, Look.TEXT)
	_cover.add_theme_font_size_override(&"font_size", Look.FS_L)
	_cover.visible = false
	_cover.pressed.connect(func() -> void: cover_pressed.emit())
	hand_area.add_child(_cover)
	_owner_tag = _make_owner_tag()
	hand_area.add_child(_owner_tag)
	action_slot = Control.new()
	action_slot.custom_minimum_size = Vector2(ACTION_WIDTH, 0)
	action_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(action_slot)


## Owner tag in the top-left corner of the hand area, inside the cockpit
## ("Main de Léa", seat colour; never over the board); "" hides it.
func set_hand_owner(text_value: String, color: Color) -> void:
	_owner_label.text = text_value
	_owner_tag.visible = text_value != "" and not _cover.visible
	_owner_dot.color = color


## Covers the hand with "Main de Léa — afficher" ("" removes the cover).
## A cover that is not [param clickable] ("Main cachée…") shows nobody's hand.
func set_cover(text_value: String, clickable: bool = true, color: Color = Look.TEXT) -> void:
	_cover.visible = text_value != ""
	_cover.add_theme_color_override(&"font_color", color if clickable else Look.TEXT_MUTED)
	_cover.text = text_value
	_cover.disabled = not clickable
	_cover.icon = Icons.tex(&"eye", 28, Look.TEXT) if clickable else null
	_cover.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if clickable else Control.CURSOR_ARROW
	hand.visible = text_value == ""
	_owner_tag.visible = text_value == "" and _owner_label.text != ""


## Hides the shifter's double-shift Heat markers (outside a plan the gear
## costs nothing: the markers would only describe a stale or foreign plan).
func clear_shift_costs() -> void:
	var neutral: Array = []
	for g in range(1, 5):
		neutral.append({"gear": g, "ok": true, "cost": 0})
	shifter.set_options(neutral)


## Dims the shifter and counters (they belong to a human who is not playing now).
func set_dimmed(on: bool) -> void:
	for c: Control in [shifter, engine_badge.get_parent() as Control]:
		c.modulate.a = 0.4 if on else 1.0


func is_covered() -> bool:
	return _cover.visible


## Message shown instead of a hand (spectator, empty hand).
func set_empty_message(text_value: String) -> void:
	_empty_label.text = text_value
	_empty_label.visible = text_value != ""


## Counters (no bump when [param animate] is false).
func set_counters(engine: int, deck: int, discard: int, animate: bool = true) -> void:
	engine_badge.set_value(engine, animate)
	deck_badge.set_value(deck, animate)
	discard_badge.set_value(discard, animate)


func engine_center() -> Vector2:
	return engine_badge.get_global_rect().get_center()


func deck_center() -> Vector2:
	return deck_badge.get_global_rect().get_center()


func discard_center() -> Vector2:
	return discard_badge.get_global_rect().get_center()


## Replaces the hand cards.
func set_hand_cards(cards: Array) -> void:
	hand.set_cards(cards)


func _counter(parent: Control, icon_id: StringName, caption: String, color: Color, tip: String) -> CounterBadge:
	var b := CounterBadge.make(icon_id, caption, color)
	b.tooltip_text = tip
	var base := Look.theme.get_stylebox(&"panel", &"Inset") if Look.theme != null else null
	if base != null:
		var sb := base.duplicate() as StyleBox
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		b.add_theme_stylebox_override(&"panel", sb)
	parent.add_child(b)
	return b


func _make_owner_tag() -> PanelContainer:
	var tag := PanelContainer.new()
	tag.theme_type_variation = &"Pill"
	tag.position = Vector2(0, -8)  # on the cockpit's top edge, clear of the strip and of lifted cards
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	tag.add_child(row)
	_owner_dot = ColorRect.new()
	_owner_dot.custom_minimum_size = Vector2(10, 10)
	_owner_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_owner_dot)
	_owner_label = Label.new()
	_owner_label.add_theme_font_size_override(&"font_size", Look.FS_S)
	row.add_child(_owner_label)
	tag.visible = false
	return tag
