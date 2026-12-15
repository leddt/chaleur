class_name CounterBadge
extends PanelContainer
## Icon + big number + caption (engine Heat, deck, discard…), with a bump
## animation when the value changes.
##
## [codeblock]
## var heat := CounterBadge.make(&"heat", "Moteur", Look.HEAT)
## heat.set_value(6)          # bumps if changed
## heat.set_value(4, false)   # no animation
## [/codeblock]

var value: int = 0
var accent: Color = Look.TEXT
var _icon: TextureRect
var _number: Label
var _caption: Label
var _tween: Tween


## Creates a badge with [param icon_id], French [param caption] and accent colour.
static func make(icon_id: StringName, caption: String, color: Color = Look.TEXT) -> CounterBadge:
	var b := CounterBadge.new()
	b.setup(icon_id, caption, color)
	return b


func _init() -> void:
	theme_type_variation = &"Inset"
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	add_child(row)
	_icon = TextureRect.new()
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_icon.custom_minimum_size = Vector2(26, 26)
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_icon)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", -4)
	row.add_child(col)
	_number = Label.new()
	_number.theme_type_variation = &"Heading"
	_number.add_theme_font_size_override(&"font_size", Look.FS_XL)
	col.add_child(_number)
	_caption = Label.new()
	_caption.theme_type_variation = &"Eyebrow"
	col.add_child(_caption)
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	set_value(0, false)


## Sets icon, caption and accent colour.
func setup(icon_id: StringName, caption: String, color: Color) -> void:
	accent = color
	_icon.texture = Icons.tex(icon_id, 26, color)
	_caption.text = caption.to_upper()
	_caption.visible = caption != ""
	_number.add_theme_color_override(&"font_color", Look.TEXT)
	tooltip_text = caption


## Updates the number; bumps and flashes the accent colour when it changes.
func set_value(new_value: int, animate: bool = true) -> void:
	var changed := new_value != value
	value = new_value
	_number.text = str(new_value)
	if changed and animate and is_inside_tree():
		_bump()


func _bump() -> void:
	if _tween != null:
		_tween.kill()
	scale = Vector2.ONE
	_tween = create_tween().set_parallel()
	_tween.tween_property(self, ^"scale", Vector2.ONE * 1.12, 0.08).set_trans(Tween.TRANS_QUAD)
	_tween.tween_method(_flash, 1.0, 0.0, 0.5)
	_tween.chain().tween_property(self, ^"scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _flash(t: float) -> void:
	_number.add_theme_color_override(&"font_color", Look.TEXT.lerp(accent, t))


func _make_custom_tooltip(for_text: String) -> Object:
	return KitTooltip.build(for_text)
