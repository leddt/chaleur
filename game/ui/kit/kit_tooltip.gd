class_name KitTooltip
extends RefCounted
## Rich tooltip content. Text convention: the first line is a title when the
## text has several lines ("Boost\nPaie 1 Chaleur…"). Use from
## [method Control._make_custom_tooltip]:
## [codeblock]
## func _make_custom_tooltip(for_text: String) -> Object:
##     return KitTooltip.build(for_text)
## [/codeblock]

const MAX_WIDTH := 320.0


## Builds the tooltip control for [param text], with an optional leading icon.
## Null for a blank text: Godot then shows no tooltip at all (it asks for a
## custom tooltip even when the tooltip text is empty, which drew an empty bubble).
static func build(text: String, icon_name: StringName = &"") -> Control:
	if text.strip_edges() == "":
		return null
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 2)
	var lines := text.split("\n", false, 1)
	var has_title := lines.size() > 1
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 6)
	box.add_child(head)
	if icon_name != &"":
		var icon := TextureRect.new()
		icon.texture = Icons.tex(icon_name, 18, Look.WARNING)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		head.add_child(icon)
	var first := _label(lines[0] if lines.size() > 0 else "", has_title)
	head.add_child(first)
	if has_title:
		box.add_child(_label(lines[1], false))
	return box


static func _label(text: String, title: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var font_size := Look.FS_M if title else Look.FS_S
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", Look.TEXT if title else Look.TEXT_MUTED)
	var width := Look.FONT_BODY.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	label.custom_minimum_size.x = minf(width + 2.0, MAX_WIDTH)
	return label
