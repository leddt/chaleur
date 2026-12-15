extends VBoxContainer
## Right-hand column: the inspector of the current mode (scrolls when long)
## above the live validation panel, pinned so it never falls below the fold.

const W := preload("res://ui/screens/track_editor/editor_widgets.gd")
const ValidationPanel := preload("res://ui/screens/track_editor/validation_panel.gd")
const PANELS: Array[Script] = [
	preload("res://ui/screens/track_editor/inspector_trace.gd"),
	preload("res://ui/screens/track_editor/inspector_spaces.gd"),
	preload("res://ui/screens/track_editor/inspector_sectors.gd"),
	preload("res://ui/screens/track_editor/inspector_decor.gd"),
	preload("res://ui/screens/track_editor/inspector_colors.gd"),
	preload("res://ui/screens/track_editor/inspector_settings.gd"),
]
const WIDTH := 330.0

var ed: TrackEditorDoc
var st: TrackEditorState
var inspectors: Array[VBoxContainer] = []
var validation: ValidationPanel
var scroll: ScrollContainer
var _locked := false


func setup(p_ed: TrackEditorDoc, p_st: TrackEditorState, tools: RefCounted) -> void:
	ed = p_ed
	st = p_st
	custom_minimum_size = Vector2(WIDTH, 0)
	add_theme_constant_override(&"separation", 10)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 12)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)
	for script in PANELS:
		var panel: VBoxContainer = script.new()
		panel.call(&"setup", ed, st, tools)
		col.add_child(panel)
		inspectors.append(panel)
	validation = ValidationPanel.new()
	add_child(validation)
	refresh()


## Shows the current mode's inspector with fresh values.
func refresh() -> void:
	if _locked != ed.read_only:
		_locked = ed.read_only
		for panel in inspectors:
			W.lock(panel, false, "")
	for i in inspectors.size():
		var panel := inspectors[i]
		panel.visible = i == int(st.mode)
		if panel.visible:
			panel.call(&"refresh")
			if ed.read_only:
				W.lock(panel, true, Txt.Editor.READ_ONLY_REASON)


func current() -> Control:
	return inspectors[int(st.mode)]
