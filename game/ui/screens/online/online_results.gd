extends "res://ui/screens/results.gd"
## Results of an online race: the host picks "Rejouer" (Net.rematch: same
## lobby, new race) or "Retour au salon" (Net.return_to_lobby); clients
## follow automatically (OnlineWatch) or quit the online game. Cars a
## computer finished for a dropped player are named under the buttons.

const OnlineWatch := preload("res://ui/screens/online/online_watch.gd")

var watch: OnlineWatch
var lobby_button: KitButton
var _invalid := false


func _build() -> void:
	watch = OnlineWatch.new()
	watch.race_over = true
	add_child(watch)
	if not Session.is_finished():
		_invalid = true  # match gone (host left, back to lobby): never a mock race here
		Router.go.call_deferred(&"lobby" if Net.is_online() else &"main_menu")
		return
	super._build()


func _entered() -> void:
	if not _invalid:
		super._entered()


func _actions() -> Control:
	var bar := Ui.hbox(12)
	bar.alignment = BoxContainer.ALIGNMENT_END
	var text := Txt.Net.RESULTS_HOST_HINT if Net.is_host() else Txt.Net.RESULTS_CLIENT_HINT
	var note := Txt.Net.taken_over_note(taken_over_names())
	var hint := Ui.label(text if note == "" else "%s\n%s" % [note, text], &"Muted", Look.FS_S)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bar.add_child(hint)
	if Net.is_host():
		lobby_button = KitButton.make(Txt.Net.RESULTS_TO_LOBBY, KitButton.Variant.SECONDARY, &"network", "L")
		lobby_button.pressed.connect(to_lobby)
		bar.add_child(lobby_button)
		replay_button = KitButton.make(Txt.UI.RESULTS_REPLAY, KitButton.Variant.PRIMARY, &"refresh", "R")
		replay_button.pressed.connect(replay)
	else:
		replay_button = KitButton.make(Txt.Net.PAUSE_LEAVE, KitButton.Variant.SECONDARY, &"arrow_left")
		replay_button.pressed.connect(_go_back)
	replay_button.custom_minimum_size = Vector2(200, 50)
	bar.add_child(replay_button)
	return bar


## Players of the lobby whose car a computer took over (they dropped).
func taken_over_names() -> Array[String]:
	var out: Array[String] = []
	var seats: Array = Net.lobby().get("seats", [])
	for p in mini(seats.size(), Session.seats.size()):
		if str((seats[p] as Dictionary).get("kind", "")) == "remote" and Session.seats[p].is_bot():
			out.append(Session.seats[p].name)
	return out


## Host: same lobby, new race (clients follow on Net.match_started).
func replay() -> void:
	if Router.is_busy() or not Net.is_host():
		return
	var why := Net.rematch()
	if why != "":
		KitToast.show_on(self, Txt.Net.error(why), &"danger", 4.0)


## Host: everyone back to the lobby (OnlineWatch follows returned_to_lobby).
func to_lobby() -> void:
	if not Router.is_busy() and Net.is_host():
		Net.return_to_lobby()


func new_race() -> void:
	to_lobby()


## Menu: leave the online game (confirmed).
func _go_back() -> void:
	if Router.is_busy():
		return
	var message := Txt.Net.LEAVE_HOST_BODY if Net.is_host() else ""
	if not await KitModal.confirm(self, Txt.Net.QUIT_TITLE, message, Txt.Net.PAUSE_LEAVE, Txt.UI.CANCEL, true):
		return
	Net.leave()
	Router.go(&"main_menu")
