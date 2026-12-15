extends Control
## Host only: "Léa a perdu la connexion", how she can come back, a countdown
## before a computer takes the car over (Net.drop_timeout), and two choices: "Un ordinateur
## prend sa place" (Net.give_seat_to_bot) or "Attendre" (Net.keep_waiting).
## The race keeps running behind it. Closes itself when the seat changes.

signal decided(give_to_bot: bool)

const Ui := preload("res://ui/screens/common/ui_bits.gd")

var seat := -1
var body_label: Label
var bot_button: KitButton
var wait_button: KitButton
var _left := -1.0
var _player := ""


static func open(host: Node, p_seat: int, player_name: String, color: Color, timeout_s: float) -> Control:
	var modal: Control = load("res://ui/screens/online/drop_modal.gd").new()
	modal.call(&"_build", p_seat, player_name, color, timeout_s)
	host.get_tree().root.add_child(modal)
	return modal


func _build(p_seat: int, player_name: String, color: Color, timeout_s: float) -> void:
	seat = p_seat
	_left = timeout_s
	_player = player_name
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var scrim := ColorRect.new()
	scrim.color = Color(Look.SCRIM, Look.SCRIM.a * 0.6)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(scrim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"ModalPanel"
	panel.custom_minimum_size = Vector2(500, 0)
	center.add_child(panel)
	var col := Ui.vbox(12)
	panel.add_child(col)
	var head := Ui.hbox(12)
	head.add_child(Ui.icon(&"warning", 32, Look.WARNING))
	var title := Ui.label(Txt.Net.DROP_TOAST.format({"name": player_name}), &"Title", Look.FS_XL)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	col.add_child(head)
	var kerb := KitKerb.new()
	kerb.custom_minimum_size = Vector2(0, 5)
	kerb.color_a = color
	col.add_child(kerb)
	body_label = Ui.label("", &"", Look.FS_M, Look.TEXT_MUTED)
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(body_label)
	var actions := Ui.hbox(10)
	actions.alignment = BoxContainer.ALIGNMENT_END
	wait_button = KitButton.make(Txt.Net.DROP_KEEP_WAITING, KitButton.Variant.SECONDARY, &"pause")
	wait_button.pressed.connect(_pick.bind(false))
	actions.add_child(wait_button)
	bot_button = KitButton.make(Txt.Net.DROP_GIVE_BOT, KitButton.Variant.PRIMARY, &"bot", "Entrée")
	bot_button.pressed.connect(_pick.bind(true))
	actions.add_child(bot_button)
	col.add_child(actions)
	bot_button.ready.connect(bot_button.grab_focus)
	_update_body()


func _process(delta: float) -> void:
	if _left < 0.0:
		return
	_left = maxf(_left - delta, 0.0)
	_update_body()


func _update_body() -> void:
	var args := {"seconds": ceili(_left), "name": _player}
	body_label.text = (Txt.Net.DROP_WAIT if _left >= 0.0 else Txt.Net.DROP_NO_TIMER).format(args)


## Closes without a choice (the player came back, or the timer ran out).
func dismiss() -> void:
	queue_free()


func _pick(give_to_bot: bool) -> void:
	decided.emit(give_to_bot)
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_pick(false)
