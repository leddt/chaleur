extends "res://trailer/trailer_shot.gd"
## S12 (bars 25-26, 8 beats): « Course locale » setup, 4 → 6 drivers.
## Real clicks: « Ajouter : Ordinateur » on b1 and b3 (5th, 6th rows), the new
## robot's level menu opened on b5 and « Agressif » picked, « Prendre le
## départ » hovered (lights up) on b7. Very slow push-in 1.0 → 1.03 from
## the top edge (only the screen margins leave the frame: no text is cut). 1 s handles: the action runs t = 1.0 .. 4.333.

const Fx := preload("res://trailer/features/features_fx.gd")
const HANDLE := 1.0
const DriverRow := preload("res://ui/screens/common/driver_row.gd")


func _init() -> void:
	duration = HANDLE + 8 * 60.0 / 144.0 + HANDLE
	bpm = 144.0


func setup() -> void:
	Settings.last_seats = []
	await go(&"setup", {"track_id": "limoilou"})
	await wait(0.5)


func timeline() -> void:
	var s := screen() as Control
	Fx.ui_push(s, 1.0, 1.03, duration, Vector2(0.5, 0.0))
	var add: BaseButton = s.get(&"table").add_buttons["bot"]
	await at(HANDLE - 0.05)
	await click(add, 0.06)
	await at(HANDLE + beat_seconds(2) - 0.05)
	await click(add, 0.06)
	await at(HANDLE + beat_seconds(4) - 0.1)
	var row := _row(4)
	if row != null:
		get_viewport().gui_release_focus()
		await click(row.level_option, 0.06)
		await at(HANDLE + beat_seconds(5))
		_pick(row.level_option, SeatInfo.AGGRESSIVE)
	await at(HANDLE + beat_seconds(6))
	var start := s.get(&"start_button") as Control
	if start != null:
		hover_at(start.get_global_rect().get_center())


func _row(i: int) -> DriverRow:
	var rows: Array = []
	for n: Node in find_all(func(x: Node) -> bool: return x is DriverRow and not x.is_queued_for_deletion()):
		rows.append(n)
	return rows[i] as DriverRow if i < rows.size() else null


## Hovers then clicks item [param idx] of [param opt]'s open popup.
func _pick(opt: OptionButton, idx: int) -> void:
	var pop := opt.get_popup()
	if pop.visible:
		pop.set_focused_item(idx)
		await wait(0.25)
		pop.id_pressed.emit(pop.get_item_id(idx))
		pop.hide()
	if opt.selected != idx:
		opt.select(idx)
		opt.item_selected.emit(idx)


func find_all(pred: Callable) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [screen()]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if bool(pred.call(n)):
			out.append(n)
		var kids := n.get_children()
		kids.reverse()
		stack.append_array(kids)
	return out
