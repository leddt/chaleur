class_name ChecklistRow
extends PanelContainer
## One line of the React checklist (DESIGN §5.2): icon, label, detail/reason,
## "Obligatoire" tag ([member mandatory_text], from ui/text), state, and an
## action button.
##
## States: &"available" (action enabled), &"required" (mandatory, still to do),
## &"done" (resolved, green check), &"disabled" (greyed, detail = reason).
##
## [codeblock]
## var row := ChecklistRow.make(&"boost", "Boost", "Paie 1 Chaleur : +1 carte Vitesse", "Booster")
## row.set_state(&"disabled", Txt.reason(&"boost_used"))
## row.action_pressed.connect(_on_boost)
## [/codeblock]

signal action_pressed

## Text of the mandatory tag (set by the caller from ui/text before make()).
static var mandatory_text := ""

var state: StringName = &"available"
var mandatory: bool = false
var _icon_bg: PanelContainer
var _icon: TextureRect
var _label: Label
var _tag: PanelContainer
var _detail: Label
var _button: KitButton
var _check: TextureRect
var _icon_id: StringName = &"info"
var _accent: Color = Look.INFO


## Creates a row. [param action_text] "" = no button (informative row).
static func make(icon_id: StringName, label: String, detail: String, action_text: String = "",
		is_mandatory: bool = false, accent: Color = Look.INFO) -> ChecklistRow:
	var row := ChecklistRow.new()
	row.setup(icon_id, label, detail, action_text, is_mandatory, accent)
	return row


func _init() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	add_child(row)
	_icon_bg = PanelContainer.new()
	_icon_bg.custom_minimum_size = Vector2(36, 36)
	_icon_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_icon_bg)
	_icon = TextureRect.new()
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_icon_bg.add_child(_icon)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override(&"separation", 0)
	row.add_child(col)
	# The label wraps and the tag sits on its own line: a long label
	# ("Payer 1 Chaleur (Régime moteur 1)") never widens the action panel.
	_label = Label.new()
	_label.add_theme_font_size_override(&"font_size", Look.FS_M)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(_label)
	_tag = _make_tag()
	_tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(_tag)
	_detail = Label.new()
	_detail.theme_type_variation = &"Caption"
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_detail)
	_check = TextureRect.new()
	_check.texture = Icons.tex(&"check", 22, Look.SUCCESS)
	_check.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_check.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_check)
	_button = KitButton.make("", KitButton.Variant.SECONDARY)
	_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_button.pressed.connect(func() -> void: action_pressed.emit())
	row.add_child(_button)


## Configures the row content.
func setup(icon_id: StringName, label: String, detail: String, action_text: String,
		is_mandatory: bool, accent: Color) -> void:
	_icon_id = icon_id
	_accent = accent
	_label.text = label
	_detail.text = detail
	_detail.visible = detail != ""
	_button.text = action_text
	_button.visible = action_text != ""
	mandatory = is_mandatory
	set_state(&"required" if is_mandatory else &"available")


## Changes the state; [param detail] (optional) replaces the detail line, e.g. a reason.
func set_state(new_state: StringName, detail: String = "") -> void:
	state = new_state
	if detail != "":
		_detail.text = detail
		_detail.visible = true
	var done := state == &"done"
	var off := state == &"disabled"
	_check.visible = done
	_button.visible = _button.text != "" and not done
	_button.variant = KitButton.Variant.PRIMARY if state == &"required" else KitButton.Variant.SECONDARY
	_button.set_disabled_reason(_detail.text if off else "")
	_tag.visible = mandatory and not done
	var icon_color := Look.TEXT_FAINT if off else (Look.SUCCESS if done else _accent)
	_icon.texture = Icons.tex(_icon_id, 22, icon_color)
	_label.add_theme_color_override(&"font_color", Look.TEXT_FAINT if off else Look.TEXT)
	_detail.add_theme_color_override(&"font_color", Look.WARNING if off else Look.TEXT_MUTED)
	_restyle(icon_color, off, done)


func _restyle(icon_color: Color, off: bool, done: bool) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(icon_color, 0.14 if not off else 0.06)
	bg.set_corner_radius_all(18)
	bg.anti_aliasing = true
	_icon_bg.add_theme_stylebox_override(&"panel", bg)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Look.SURFACE_LO if off else (Color(Look.SUCCESS, 0.06) if done else Look.SURFACE_HI)
	panel.set_corner_radius_all(Look.RADIUS_M)
	panel.content_margin_left = 8
	panel.content_margin_right = 8
	panel.content_margin_top = 6
	panel.content_margin_bottom = 6
	panel.border_width_left = 3
	panel.border_color = Look.DANGER if state == &"required" else Color(0, 0, 0, 0)
	panel.anti_aliasing = true
	add_theme_stylebox_override(&"panel", panel)


func _make_tag() -> PanelContainer:
	var tag := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Look.DANGER, 0.18)
	sb.set_corner_radius_all(99)
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.anti_aliasing = true
	tag.add_theme_stylebox_override(&"panel", sb)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var text := Label.new()
	text.text = mandatory_text
	text.add_theme_font_size_override(&"font_size", Look.FS_XS)
	text.add_theme_color_override(&"font_color", Look.DANGER.lightened(0.25))
	tag.add_child(text)
	return tag
