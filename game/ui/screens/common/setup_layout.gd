extends RefCounted
## Frame shared by the race preparation screens (local setup, online lobby
## room, DESIGN §17): a fixed left column (CIRCUIT, then MODULE GARAGE) and
## an expanding right column ending with the drivers panel (table, then the
## flat footer under a divider). One level of panel surfaces: nothing inside
## a panel is drawn as a card.

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const LEFT_WIDTH := 400.0
const GAP := 20
const STACK := 14


## Adds the two columns to [param parent]: [left VBox, right VBox].
static func columns(parent: Control) -> Array[VBoxContainer]:
	var cols := Ui.hbox(GAP)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(cols)
	var left := Ui.vbox(STACK)
	left.custom_minimum_size = Vector2(LEFT_WIDTH, 0)
	cols.add_child(left)
	var right := Ui.vbox(STACK)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	return [left, right] as Array[VBoxContainer]


## The drivers panel: [param table] on top, [param footer] at the bottom
## (fills the free height of its column).
static func drivers_panel(table: Control, footer: Control) -> PanelContainer:
	var panel := Ui.panel(&"", 16)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var col := Ui.vbox(10)
	panel.add_child(col)
	col.add_child(table)
	col.add_child(Ui.spacer(false))
	col.add_child(Ui.divider())
	col.add_child(footer)
	return panel
