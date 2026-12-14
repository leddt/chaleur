extends PanelContainer
## Top of the lobby room's right column (DESIGN §17), kept to one line of
## content: the host's « INVITER DES AMIS » (share code or address, other
## addresses, « Copier ») or the client's « PARTIE EN LIGNE » (connection
## status and what happens next).

signal copied(text: String)

const Ui := preload("res://ui/screens/common/ui_bits.gd")

var is_host := false
var code_label: Label
var share_lines: Label
var copy_button: KitButton
var _hint: Label
var _share_value := ""


func build(host: bool) -> void:
	is_host = host
	var sb := get_theme_stylebox(&"panel").duplicate() as StyleBox
	if sb != null:
		for side: Side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			sb.set_content_margin(side, 16)
		add_theme_stylebox_override(&"panel", sb)
	var col := Ui.vbox(6)
	add_child(col)
	col.add_child(Ui.section_title(Txt.Net.SHARE_TITLE if host else Txt.Net.CLIENT_PANEL, &"network"))
	var row := Ui.hbox(16)
	col.add_child(row)
	code_label = Ui.label("", &"Title", Look.FS_XL if host else Look.FS_L)
	code_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(code_label)
	var notes := Ui.vbox(0)
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(notes)
	share_lines = Ui.label("", &"Muted", Look.FS_S)
	share_lines.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notes.add_child(share_lines)
	_hint = Ui.label("", &"Muted", Look.FS_S)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.visible = host
	notes.add_child(_hint)
	copy_button = KitButton.make(Txt.Net.COPY, KitButton.Variant.SECONDARY, &"deck", "C")
	copy_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	copy_button.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(_share_value)
		copied.emit(_share_value))
	row.add_child(copy_button)


## [param hints] = Net.hints(); [param status_text]: Txt.Net.status(Net.status);
## [param full]: no online place waits for a player.
func refresh(hints: Dictionary, status_text: String, full: bool) -> void:
	if not is_host:
		code_label.text = status_text
		share_lines.text = Txt.Net.WAIT_HOST
		copy_button.visible = false
		return
	var code := str(hints.get("code", ""))
	code_label.add_theme_font_size_override(&"font_size", Look.FS_XL if code != "" and not full else Look.FS_L)
	var public := str(hints.get("public", ""))
	var lan: Array = hints.get("lan", [])
	if code != "":
		code_label.text = code
		share_lines.text = Txt.Net.HINT_CODE.format({"code": code}) if full else ""
		_hint.text = Txt.Net.SHARE_CODE_HINT
		_share_value = code
	else:
		var lines := Txt.Net.share_lines(hints)
		if not status_text in ["", Txt.Net.status("hosting")]:
			lines = PackedStringArray([status_text])  # relay lost: the code is gone
		_share_value = public if public != "" else (str(lan[0]) if not lan.is_empty() else "")
		code_label.text = _share_value if _share_value != "" else Txt.Net.ROOM_OPEN
		share_lines.text = "\n".join(lines)
		_hint.text = Txt.Net.SHARE_DIRECT_HINT
	if full:
		code_label.text = Txt.Net.ROOM_FULL
	share_lines.visible = share_lines.text != ""
	code_label.tooltip_text = _share_value
	copy_button.visible = _share_value != ""
