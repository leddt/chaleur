extends Control
## Short explanation of the Garage module shown when the draft opens (and
## from the "?" button): three illustrated points and "C'est parti".
## Add it to a screen, then [code]await intro.closed[/code].

signal closed

const Ui := preload("res://ui/screens/common/ui_bits.gd")

var _panel: PanelContainer
var _done := false


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 50
	var scrim := ColorRect.new()
	scrim.color = Look.SCRIM
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(scrim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	_panel.theme_type_variation = &"ModalPanel"
	center.add_child(_panel)
	var col := Ui.vbox(18)
	_panel.add_child(col)
	var head := Ui.hbox(12)
	head.add_child(Ui.icon(&"settings", 34, Look.MUSTARD))
	var titles := Ui.vbox(0)
	titles.add_child(Ui.label(Txt.UI.GARAGE_INTRO_EYEBROW.to_upper(), &"Eyebrow"))
	titles.add_child(Ui.label(Txt.UI.GARAGE_INTRO_TITLE, &"Title", Look.FS_XXL))
	head.add_child(titles)
	col.add_child(head)
	var kerb := KitKerb.new()
	kerb.custom_minimum_size = Vector2(0, 6)
	col.add_child(kerb)
	var points := Ui.hbox(18)
	for item: Array in Txt.UI.GARAGE_INTRO_POINTS:
		points.add_child(_point(StringName(item[0]), str(item[1]), str(item[2])))
	col.add_child(points)
	var foot := Ui.hbox(10)
	var note := Ui.hint(Txt.UI.GARAGE_INTRO_NOTE, 520)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(note)
	var go := KitButton.make(Txt.UI.GARAGE_INTRO_GO, KitButton.Variant.PRIMARY, &"play", "Entrée")
	go.pressed.connect(close)
	go.ready.connect(go.grab_focus)
	foot.add_child(go)
	col.add_child(foot)


func close() -> void:
	if _done:
		return
	_done = true
	closed.emit()
	var tw := create_tween()
	tw.tween_property(self, ^"modulate:a", 0.0, Look.T_FAST)
	tw.tween_callback(queue_free)


func _ready() -> void:
	modulate.a = 0.0
	create_tween().tween_property(self, ^"modulate:a", 1.0, Look.T_MED)


func _point(icon_name: StringName, title: String, text: String) -> Control:
	var col := Ui.vbox(8)
	col.custom_minimum_size = Vector2(230, 0)
	var badge := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Look.SURFACE_TOP
	sb.set_corner_radius_all(28)
	for side: int in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		sb.set_content_margin(side, 12)
	badge.add_theme_stylebox_override(&"panel", sb)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	badge.add_child(Ui.icon(icon_name, 30, Look.MUSTARD))
	col.add_child(badge)
	col.add_child(Ui.label(title, &"Heading", Look.FS_L))
	var body := Ui.hint(text, 230)
	body.add_theme_color_override(&"font_color", Look.TEXT)
	col.add_child(body)
	return col
