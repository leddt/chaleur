extends PanelContainer
## Race top bar (52 px, DESIGN §5.4): menu, the 9-step tracker with the
## acting player, then skip / animation speed / journal / help buttons.

signal menu_pressed
signal help_pressed
signal journal_pressed
signal skip_pressed
signal speed_changed(speed: float)

const R := preload("res://ui/text/txt_race.gd")
const HEIGHT := 52.0
const SPEEDS: Array[float] = [1.0, 1.6, 0.0]

var tracker: StepTracker
var skip_button: KitButton
var speed_button: KitButton
var journal_button: KitButton
var help_button: KitButton
var menu_button: KitButton


func _init() -> void:
	custom_minimum_size = Vector2(0, HEIGHT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Look.SURFACE_LO, 0.97)
	sb.border_width_bottom = 2
	sb.border_color = Look.LINE_SOFT
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 8
	add_theme_stylebox_override(&"panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 4)
	add_child(row)
	menu_button = _icon_button(row, &"menu", R.TIP_MENU)
	menu_button.pressed.connect(func() -> void: menu_pressed.emit())
	tracker = StepTracker.new()
	tracker.compact = true
	tracker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tracker)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	skip_button = KitButton.make(R.SKIP_ANIMATION, KitButton.Variant.SECONDARY, &"fast_forward", "Espace")
	skip_button.tooltip_text = R.TIP_SKIP
	skip_button.visible = false
	skip_button.pressed.connect(func() -> void: skip_pressed.emit())
	row.add_child(skip_button)
	speed_button = KitButton.make("", KitButton.Variant.GHOST, &"play")
	speed_button.custom_minimum_size = Vector2(112, 0)
	speed_button.pressed.connect(_cycle_speed)
	row.add_child(speed_button)
	journal_button = _icon_button(row, &"journal", R.TIP_JOURNAL)
	journal_button.pressed.connect(func() -> void: journal_pressed.emit())
	help_button = _icon_button(row, &"help", R.TIP_HELP)
	help_button.pressed.connect(func() -> void: help_pressed.emit())
	_sync_speed()


## Shows the skip button while the director plays beats; the speed button
## shrinks to its icon meanwhile so the bar fits 1280 px.
func set_busy(busy: bool) -> void:
	skip_button.visible = busy
	_sync_speed()


func _icon_button(parent: Control, icon_id: StringName, tip: String) -> KitButton:
	var b := KitButton.make("", KitButton.Variant.GHOST, icon_id)
	b.tooltip_text = tip
	parent.add_child(b)
	return b


func _cycle_speed() -> void:
	var settings := get_node_or_null(^"/root/Settings")
	if settings == null:
		return
	var now := float(settings.get(&"anim_speed"))
	var i := 0
	for k in SPEEDS.size():
		if is_equal_approx(SPEEDS[k], now):
			i = k
	var next := SPEEDS[(i + 1) % SPEEDS.size()]
	settings.set(&"anim_speed", next)
	_sync_speed()
	speed_changed.emit(next)


func _sync_speed() -> void:
	var settings := get_node_or_null(^"/root/Settings") if is_inside_tree() else null
	var now := float(settings.get(&"anim_speed")) if settings != null else 1.0
	var compact := skip_button != null and skip_button.visible
	speed_button.text = "" if compact else R.speed_label(now)
	speed_button.custom_minimum_size.x = 0.0 if compact else 112.0
	speed_button.icon_name = &"play" if is_equal_approx(now, 1.0) else &"fast_forward"
	speed_button.tooltip_text = "%s\n%s" % [R.TIP_SPEED, R.speed_label(now)] if compact else R.TIP_SPEED


func _ready() -> void:
	_sync_speed()
