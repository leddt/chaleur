class_name KitButton
extends Button
## Themed button with variants, optional icon, hotkey hint and an explicit
## "why is this disabled" reason.
##
## [codeblock]
## var b := KitButton.make("Valider", KitButton.Variant.PRIMARY, &"check")
## b.hotkey = "Entrée"                     # keycap hint + keyboard shortcut
## b.set_disabled_reason("Choisis 3 cartes")  # disables + tooltip; "" re-enables
## [/codeblock]
## Plays [code]Sfx.play(&"ui_hover")[/code] / [code]Sfx.play(&"ui_click")[/code] when available
## (through KitFx; it does not use Sfx.bind_button, which is for plain Buttons).

enum Variant { PRIMARY, SECONDARY, GHOST, DANGER }

const _VARIATIONS := {
	Variant.PRIMARY: &"PrimaryButton",
	Variant.SECONDARY: &"SecondaryButton",
	Variant.GHOST: &"GhostButton",
	Variant.DANGER: &"DangerButton",
}
const _KEY_NAMES := {
	"Entrée": KEY_ENTER, "Échap": KEY_ESCAPE, "Espace": KEY_SPACE, "Tab": KEY_TAB,
	"←": KEY_LEFT, "→": KEY_RIGHT, "↑": KEY_UP, "↓": KEY_DOWN,
}

## Visual weight of the button.
@export var variant: Variant = Variant.SECONDARY:
	set(value):
		variant = value
		theme_type_variation = _VARIATIONS[value]
		_refresh_hotkey()

## Icon from [Icons] shown before the text ("" = none).
@export var icon_name: StringName = &"":
	set(value):
		icon_name = value
		_refresh_icon()

## Cue played on press (&"ui_back" for back / cancel buttons).
@export var press_cue: StringName = &"ui_click"

## Key label shown as a keycap (e.g. "Entrée", "Espace", "B"). Also bound as shortcut.
@export var hotkey: String = "":
	set(value):
		hotkey = value
		_refresh_hotkey()

const _STATES: Array[StringName] = [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]

var _reason: String = ""
var _tip: String = "" ## tooltip while enabled (restored when re-enabled)
var _keycap: PanelContainer
var _tween: Tween


## Convenience constructor.
static func make(label: String, kind: Variant = Variant.SECONDARY, icon_id: StringName = &"",
		key: String = "") -> KitButton:
	var b := KitButton.new()
	b.text = label
	b.variant = kind
	b.icon_name = icon_id
	b.hotkey = key
	return b


func _init() -> void:
	theme_type_variation = _VARIATIONS[variant]
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	button_down.connect(_on_down)
	button_up.connect(_on_up)
	pressed.connect(_on_pressed)
	resized.connect(_on_resized)


func _ready() -> void:
	_refresh_icon()
	_refresh_hotkey()


## Disables the button with a French explanation shown as tooltip
## (and in [method disabled_reason]). An empty reason enables it again and
## restores the tooltip it had while enabled.
func set_disabled_reason(reason: String) -> void:
	if _reason == "":
		_tip = tooltip_text
	_reason = reason
	disabled = reason != ""
	tooltip_text = reason if disabled else _tip
	# Tab skips disabled buttons (the reason still shows on hover).
	focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN if disabled else Control.CURSOR_POINTING_HAND
	if _keycap != null:
		_keycap.modulate.a = 0.45 if disabled else 1.0


## Current disabled reason ("" when enabled).
func disabled_reason() -> String:
	return _reason


func _make_custom_tooltip(for_text: String) -> Object:
	return KitTooltip.build(for_text, &"warning" if disabled else &"")


func _refresh_icon() -> void:
	icon = Icons.tex(icon_name, 22) if icon_name != &"" else null


func _refresh_hotkey() -> void:
	if _keycap != null:
		_keycap.queue_free()
		_keycap = null
	for state: StringName in _STATES:
		remove_theme_stylebox_override(state)
	shortcut = null
	if hotkey == "":
		return
	_keycap = KitKeycap.make(hotkey)
	_keycap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_keycap, false, Node.INTERNAL_MODE_FRONT)
	# Reserve room on the right for the keycap by widening the content margin.
	var pad := _keycap.get_combined_minimum_size().x + 8.0
	for state: StringName in _STATES:
		var sb := _base_stylebox(state)
		if sb == null:
			continue
		var copy := sb.duplicate() as StyleBox
		copy.content_margin_right += pad
		add_theme_stylebox_override(state, copy)
	_bind_shortcut()
	_on_resized()


## Stylebox from the global theme for the current variation (independent of overrides).
func _base_stylebox(state: StringName) -> StyleBox:
	var tree := Engine.get_main_loop() as SceneTree
	var global_theme: Theme = tree.root.theme if tree != null else null
	if global_theme != null and global_theme.has_stylebox(state, theme_type_variation):
		return global_theme.get_stylebox(state, theme_type_variation)
	return ThemeDB.get_default_theme().get_stylebox(state, &"Button")


func _bind_shortcut() -> void:
	var keycode: Key = _KEY_NAMES.get(hotkey, KEY_NONE)
	if keycode == KEY_NONE:
		keycode = OS.find_keycode_from_string(hotkey)
	if keycode == KEY_NONE:
		return
	var event := InputEventKey.new()
	event.keycode = keycode
	var sc := Shortcut.new()
	sc.events = [event]
	shortcut = sc
	shortcut_in_tooltip = false


func _on_resized() -> void:
	pivot_offset = size * 0.5
	if _keycap != null:
		var cap := _keycap.get_combined_minimum_size()
		_keycap.size = cap
		_keycap.position = Vector2(size.x - cap.x - 12.0, (size.y - cap.y) * 0.5 - 1.0)


func _on_hover(inside: bool) -> void:
	if disabled or Engine.is_editor_hint():
		return
	if inside:
		KitFx.sfx(self, &"ui_hover")
	_animate_scale(Vector2.ONE * (1.03 if inside else 1.0), Look.T_FAST)


func _on_down() -> void:
	if not disabled:
		_animate_scale(Vector2.ONE * 0.97, 0.06)


func _on_up() -> void:
	_animate_scale(Vector2.ONE * (1.03 if is_hovered() else 1.0), Look.T_FAST)


func _on_pressed() -> void:
	KitFx.sfx(self, press_cue)


func _animate_scale(target: Vector2, seconds: float) -> void:
	if _tween != null:
		_tween.kill()
	if not is_inside_tree():
		return
	_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, ^"scale", target, seconds)
