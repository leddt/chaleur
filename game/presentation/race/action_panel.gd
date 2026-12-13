extends PanelContainer
## Right-hand action panel (DESIGN §5.2): eyebrow, title, a wrapped 2-line
## instruction, a body (checklist rows, summary lines) and a footer with one
## primary button and an optional secondary one. Anchored bottom-right, it
## grows upward when its content needs more room (the body scrolls past
## MAX_BODY px); the HUD then moves the board's free area out of its way.

const R := preload("res://ui/text/txt_race.gd")
const WIDTH := 372.0
const MIN_HEIGHT := 184.0
const MAX_BODY := 340.0

var _eyebrow: Label
var _title: Label
var _text: Label
var _body: VBoxContainer
var _scroll: ScrollContainer
var _more: Label ## "more below" cue when the body scrolls
var _footer: HBoxContainer
var _primary: KitButton
var _secondary: KitButton
var _primary_cb: Callable
var _secondary_cb: Callable
var _accent_bar: ColorRect


func _init() -> void:
	theme_type_variation = &"Raised"
	custom_minimum_size = Vector2(WIDTH, MIN_HEIGHT)
	var outer := HBoxContainer.new()
	outer.add_theme_constant_override(&"separation", 10)
	add_child(outer)
	_accent_bar = ColorRect.new()
	_accent_bar.custom_minimum_size = Vector2(4, 0)
	_accent_bar.color = Look.MUSTARD
	outer.add_child(_accent_bar)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override(&"separation", 4)
	outer.add_child(col)
	_eyebrow = Label.new()
	_eyebrow.theme_type_variation = &"Eyebrow"
	col.add_child(_eyebrow)
	_title = Label.new()
	_title.theme_type_variation = &"Heading"
	_title.add_theme_font_size_override(&"font_size", Look.FS_L)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(_title)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_color_override(&"font_color", Look.TEXT_MUTED)
	_text.custom_minimum_size = Vector2(WIDTH - 40, 0)
	col.add_child(_text)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override(&"separation", 4)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_body)
	_body.minimum_size_changed.connect(_fit_scroll)
	_more = Label.new()
	_more.text = R.MORE_ACTIONS
	_more.theme_type_variation = &"Caption"
	_more.add_theme_color_override(&"font_color", Look.MUSTARD)
	_more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_more.visible = false
	col.add_child(_more)
	_scroll.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _update_more())
	_footer = HBoxContainer.new()
	_footer.alignment = BoxContainer.ALIGNMENT_END
	_footer.add_theme_constant_override(&"separation", 8)
	col.add_child(_footer)
	_secondary = KitButton.make("", KitButton.Variant.GHOST)
	_secondary.pressed.connect(func() -> void:
		if _secondary_cb.is_valid():
			_secondary_cb.call())
	_secondary.visible = false
	_footer.add_child(_secondary)
	_primary = KitButton.make("", KitButton.Variant.PRIMARY, &"", "Entrée")
	_primary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_primary.visible = false  # never a label-less bar before the first header
	_primary.pressed.connect(func() -> void:
		if _primary_cb.is_valid():
			_primary_cb.call())
	_footer.add_child(_primary)


## Replaces the header and empties the body and footer.
func show_header(eyebrow: String, title: String, text_value: String, accent: Color = Look.MUSTARD) -> void:
	_eyebrow.text = eyebrow.to_upper()
	_eyebrow.visible = eyebrow != ""
	_title.text = title
	_text.text = text_value
	_text.visible = text_value != ""
	_accent_bar.color = accent
	clear_body()
	set_primary("", Callable())
	set_secondary("", Callable())


func clear_body() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()


func add_body(control: Control) -> void:
	_body.add_child(control)


## A label line in the body; returns it (for live updates).
func add_line(text_value: String, color: Color = Look.TEXT, font_size: int = Look.FS_M, icon: StringName = &"") -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	if icon != &"":
		var tex := TextureRect.new()
		tex.texture = Icons.tex(icon, 18, color)
		tex.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		row.add_child(tex)
	var label := Label.new()
	label.text = text_value
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_font_size_override(&"font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	_body.add_child(row)
	return label


func _fit_scroll() -> void:
	_scroll.custom_minimum_size.y = minf(_body.get_combined_minimum_size().y, MAX_BODY)
	_update_more.call_deferred()


## Shows the "more below" cue while rows are hidden under the fold.
func _update_more() -> void:
	var bar := _scroll.get_v_scroll_bar()
	var hidden := _body.get_combined_minimum_size().y - (bar.value + _scroll.custom_minimum_size.y)
	_more.visible = hidden > 8.0


## Primary button ("" hides). [param reason] non-empty disables it with that explanation.
func set_primary(text_value: String, callback: Callable, reason: String = "", icon: StringName = &"") -> void:
	_primary.text = text_value
	_primary.icon_name = icon
	_primary.visible = text_value != ""
	_primary_cb = callback
	_primary.set_disabled_reason(reason)


## Secondary (ghost) button ("" hides).
func set_secondary(text_value: String, callback: Callable, icon: StringName = &"") -> void:
	_secondary.text = text_value
	_secondary.icon_name = icon
	_secondary.visible = text_value != ""
	_secondary_cb = callback


func body_count() -> int:
	return _body.get_child_count()


func primary_button() -> KitButton:
	return _primary

