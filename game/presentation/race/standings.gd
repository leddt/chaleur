extends VBoxContainer
## Left standings column (DESIGN §5.4): one PlayerBadge per car in race order
## (finished cars first by rank), with gear, engine Heat, lap and status
## (planned ✓ / acting ▶ / finished 🏁) and the seat kind (bot / remote).

const R := preload("res://ui/text/txt_race.gd")
const WIDTH := 230.0

var _rows: Dictionary = {} ## player -> PlayerBadge
var _title: Label


func _init() -> void:
	custom_minimum_size = Vector2(WIDTH, 0)
	add_theme_constant_override(&"separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = Label.new()
	_title.text = R.STANDINGS_TITLE.to_upper()
	_title.theme_type_variation = &"Eyebrow"
	add_child(_title)


## Creates the rows (once per match).
func setup(names: Array, colors: Array, kinds: Array) -> void:
	for row: Node in _rows.values():
		row.queue_free()
	_rows.clear()
	for p in names.size():
		var badge := PlayerBadge.new()
		badge.custom_minimum_size = Vector2(WIDTH - 6, 0)
		badge.set_player(str(names[p]), colors[p], p + 1)
		badge.set_kind(kinds[p])
		badge.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(badge)
		_rows[p] = badge


## Refreshes every row from the view model. [param statuses]: player -> StringName.
func refresh(vm: RefCounted, names: Array, colors: Array, statuses: Dictionary, laps: int) -> void:
	var order: Array[int] = vm.call(&"race_order")
	for i in order.size():
		var p := order[i]
		var badge: PlayerBadge = _rows.get(p)
		if badge == null:
			continue
		var st: Dictionary = vm.call(&"player", p)
		badge.set_player(str(names[p]), colors[p], i + 1)
		badge.set_stats(int(st.get("gear", 1)), int(st.get("engine", 0)), int(st.get("lap", 1)), laps)
		var status: StringName = statuses.get(p, &"waiting")
		badge.set_status(status)
		badge.active = status == &"active"
		move_child(badge, i + 1)


## Online: marks a disconnected player's row (dimmed, warning icon) or
## restores its seat-kind icon ([param kind]: &"human" / &"bot" / &"network").
func set_dropped(p: int, dropped: bool, kind: StringName, tooltip: String = "") -> void:
	var badge: PlayerBadge = _rows.get(p)
	if badge == null:
		return
	badge.set_kind(&"warning" if dropped else kind)
	badge.modulate = Color(1, 1, 1, 0.55) if dropped else Color.WHITE
	badge.set_meta(&"dropped", dropped)
	if dropped and tooltip != "":
		badge.tooltip_text = "%s\n%s" % [badge.tooltip_text.get_slice("\n", 0), tooltip]


## Short flash of a row (Heat paid, spin-out…).
func flash(p: int, color: Color) -> void:
	var badge: PlayerBadge = _rows.get(p)
	if badge == null or not is_inside_tree():
		return
	var tw := badge.create_tween()
	tw.tween_property(badge, ^"modulate", color.lightened(0.4), 0.08)
	var rest := Color(1, 1, 1, 0.55) if bool(badge.get_meta(&"dropped", false)) else Color.WHITE
	tw.tween_property(badge, ^"modulate", rest, 0.5)


## Global centre of a player's row (Vector2.ZERO if unknown).
func row_center(p: int) -> Vector2:
	var badge: PlayerBadge = _rows.get(p)
	return badge.get_global_rect().get_center() if badge != null else Vector2.ZERO


func row_of(p: int) -> PlayerBadge:
	return _rows.get(p)
