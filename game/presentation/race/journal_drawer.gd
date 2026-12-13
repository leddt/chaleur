extends PanelContainer
## Side drawer with the race journal (DESIGN §5.2): one French sentence per
## event (Txt.event, seat-coloured), grouped under "Manche N · Tour de Léa"
## headers. Fed by the director as beats play, so it never spoils the future.

const R := preload("res://ui/text/txt_race.gd")
const WIDTH := 380.0
const MAX_LINES := 600

var _text: RichTextLabel
var _open := false
var _lines := 0
var _round := 0


func _init() -> void:
	theme_type_variation = &"ModalPanel"
	custom_minimum_size = Vector2(WIDTH, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 8)
	add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var icon := TextureRect.new()
	icon.texture = Icons.tex(&"journal", 22, Look.MUSTARD)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	head.add_child(icon)
	var title := Label.new()
	title.text = R.JOURNAL_TITLE
	title.theme_type_variation = &"Heading"
	title.add_theme_font_size_override(&"font_size", Look.FS_L)
	head.add_child(title)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.scroll_following = true
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_size_override(&"normal_font_size", Look.FS_S)
	_text.add_theme_font_size_override(&"bold_font_size", Look.FS_S)
	_text.text = "[color=%s]%s[/color]" % [Look.hex(Look.TEXT_FAINT), R.JOURNAL_EMPTY]
	col.add_child(_text)
	visible = false


func is_open() -> bool:
	return _open


func toggle() -> void:
	set_open(not _open)


func set_open(open: bool) -> void:
	_open = open
	if not is_inside_tree():
		visible = open
		return
	visible = true
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, ^"modulate:a", 1.0 if open else 0.0, Look.T_MED)
	if open:
		_text.scroll_to_line(maxi(0, _text.get_line_count() - 1))
	else:
		tw.tween_callback(hide)


## Adds a header line ("Manche 3 · Tour de Léa") in [param color].
func add_header(text_value: String, color: Color) -> void:
	if _lines == 0:
		_text.clear()
	_text.append_text("\n[font_size=%d][color=%s][b]%s[/b][/color][/font_size]\n" % [Look.FS_M, Look.hex(color), text_value])
	_lines += 1


## Adds one BBCode sentence.
func add_sentence(bbcode: String) -> void:
	if bbcode == "":
		return
	if _lines == 0:
		_text.clear()
	_text.append_text("• " + bbcode + "\n")
	_lines += 1
	if _lines > MAX_LINES:
		_text.remove_paragraph(0)


func line_count() -> int:
	return _lines
