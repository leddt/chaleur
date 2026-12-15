extends VBoxContainer
## Base of the right-hand inspector panels (one per editor mode).
## Subclasses build their controls in [method _build] and re-sync them,
## without emitting, in [method refresh].

const W := preload("res://ui/screens/track_editor/editor_widgets.gd")
const Ui := preload("res://ui/screens/common/ui_bits.gd")
const SpaceEdit := preload("res://ui/screens/track_editor/space_edit.gd")

var ed: TrackEditorDoc
var st: TrackEditorState
var tools: RefCounted ## editor_tools.gd
## True while refresh() writes values (change handlers ignore them).
var syncing := false


func setup(p_ed: TrackEditorDoc, p_st: TrackEditorState, p_tools: RefCounted) -> void:
	ed = p_ed
	st = p_st
	tools = p_tools
	add_theme_constant_override(&"separation", 12)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build()


func _build() -> void:
	pass


## Re-reads the document and selection into the controls.
func refresh() -> void:
	syncing = true
	_sync()
	syncing = false


func _sync() -> void:
	pass


## Undo step before an edit from this panel (false: read-only or syncing).
func edit(tag: StringName = &"") -> bool:
	return not syncing and tools.edit(tag)
