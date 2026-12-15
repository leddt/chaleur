extends "res://ui/screens/track_editor/inspector_base.gd"
## Secteurs inspector: the stretch between two corners holding the clicked
## space, and the side of its race line (inner by default).

var info: Label
var range_label: Label
var sides: HBoxContainer
var numbers: CheckButton


func _build() -> void:
	var col := W.section(self, Txt.Editor.MODES[2], &"flag")
	info = Ui.label("", &"Heading", Look.FS_L)
	col.add_child(info)
	range_label = Ui.hint("")
	col.add_child(range_label)
	col.add_child(Ui.label(Txt.Editor.RACE_LINE, &"", Look.FS_M))
	sides = Ui.segmented(Txt.Editor.RACE_LINE_SIDES, 0, _on_side)
	col.add_child(sides)
	numbers = W.switch(Txt.Editor.SHOW_NUMBERS, func(on: bool) -> void:
		st.show_numbers = on
		st.selection_changed.emit())
	numbers.set_meta(&"never_lock", true)
	col.add_child(HSeparator.new())
	col.add_child(numbers)


func _sync() -> void:
	var n := st.space_count()
	var list := SpaceEdit.sectors(ed.doc, n)
	var has := st.sector >= 0 and st.sector < list.size()
	numbers.set_pressed_no_signal(st.show_numbers)
	sides.visible = has
	info.visible = has
	if not has:
		range_label.text = Txt.Editor.NO_SECTOR % list.size()
		return
	var sector := list[st.sector]
	info.text = Txt.Editor.SECTOR_TITLE % [st.sector + 1, list.size()]
	range_label.text = Txt.Editor.SECTOR_RANGE % [
		SpaceEdit.display_number(ed.doc, n, int(sector["from"])),
		SpaceEdit.display_number(ed.doc, n, int(sector["to"])),
		SpaceEdit.sector_length(sector, n)]
	Ui.set_segment(sides, 1 if SpaceEdit.is_flipped(ed.doc, int(sector["key"])) else 0)


func _on_side(_i: int) -> void:
	if not syncing:
		tools.spaces.toggle_sector_flip()
