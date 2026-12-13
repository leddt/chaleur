extends "res://ui/screens/track_editor/inspector_base.gd"
## Couleurs inspector: asphalt (base, grain light / dark or automatic grain)
## and every line / kerb / foliage colour of the `colors` block.

## TrackStyle fields edited by plain colour rows (Txt.Editor.COLOR_LABELS keys).
const FIELDS: Array[String] = [
	"race_line", "kerb_a", "kerb_b", "centerline", "start_line", "corner_line", "space_edge",
	"vegetation_a", "vegetation_b",
]

var asphalt: ColorPickerButton
var grain_light: ColorPickerButton
var grain_dark: ColorPickerButton
var grain_lock: CheckButton
var pickers: Dictionary = {} ## field -> ColorPickerButton


func _build() -> void:
	var col := W.section(self, Txt.Editor.COLORS_TITLE, &"refresh")
	asphalt = W.color_button(_on_color.bind("asphalt"))
	col.add_child(W.row(Txt.Editor.ASPHALT, asphalt))
	grain_lock = W.switch(Txt.Editor.GRAIN_LOCK, _on_lock)
	col.add_child(grain_lock)
	grain_light = W.color_button(_on_color.bind("grain_light"))
	col.add_child(W.row(Txt.Editor.GRAIN_LIGHT, grain_light))
	grain_dark = W.color_button(_on_color.bind("grain_dark"))
	col.add_child(W.row(Txt.Editor.GRAIN_DARK, grain_dark))
	col.add_child(HSeparator.new())
	for field in FIELDS:
		var b := W.color_button(_on_color.bind(field), field == "space_edge")
		pickers[field] = b
		col.add_child(W.row(str(Txt.Editor.COLOR_LABELS[field]), b))
	var reset := KitButton.make(Txt.Editor.RESET_COLORS, KitButton.Variant.GHOST, &"refresh")
	reset.pressed.connect(_on_reset)
	col.add_child(reset)


func _sync() -> void:
	var s := ed.doc.style
	asphalt.color = s.asphalt
	grain_lock.set_pressed_no_signal(s.grain_locked)
	grain_light.color = s.grain_light
	grain_dark.color = s.grain_dark
	grain_light.disabled = s.grain_locked or ed.read_only
	grain_dark.disabled = s.grain_locked or ed.read_only
	for field: String in pickers:
		(pickers[field] as ColorPickerButton).color = s.get(field)


func _on_color(color: Color, field: String) -> void:
	if not edit(StringName("color_" + field)):
		return
	var s := ed.doc.style
	if field != "space_edge":
		color.a = 1.0
	s.set(field, color)
	if s.grain_locked:
		s.grain_dark = TrackStyle.derive_dark(s.asphalt)
		s.grain_light = TrackStyle.derive_light(s.asphalt)
		grain_light.color = s.grain_light
		grain_dark.color = s.grain_dark
	ed.notify(TrackEditorDoc.STYLE)


func _on_lock(on: bool) -> void:
	if not edit():
		return
	var s := ed.doc.style
	s.grain_locked = on
	if on:
		s.grain_dark = TrackStyle.derive_dark(s.asphalt)
		s.grain_light = TrackStyle.derive_light(s.asphalt)
	ed.notify(TrackEditorDoc.STYLE)
	refresh()


func _on_reset() -> void:
	if not edit():
		return
	var fresh := TrackStyle.new()
	for prop in fresh.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			ed.doc.style.set(prop["name"], fresh.get(prop["name"]))
	ed.notify(TrackEditorDoc.STYLE)
	refresh()
