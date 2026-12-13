extends "res://ui/screens/garage.gd"
## Garage draft of an online match: the banner names the remote picker
## ("En attente de Léa…"), a client's pick is locked until the host answers
## (refusals shown with their Txt reason), seat takeovers pump the bots, and
## quitting leaves the online game. Disconnects: OnlineWatch.

const OnlineWatch := preload("res://ui/screens/online/online_watch.gd")

var watch: OnlineWatch
## Client: a pick / ready was sent and the host has not answered yet.
var sent := false


func _build() -> void:
	watch = OnlineWatch.new()
	add_child(watch)
	super._build()
	Session.command_refused.connect(_on_refused)
	Session.seats_changed.connect(_on_seats_changed)


func _refresh_turn() -> void:
	super._refresh_turn()
	var picker := Draft.picker()
	var s := Session.seat(picker)
	if s != null and s.is_remote():
		draft.set_picker(Txt.Net.waiting_remote([s.name]), Palette.player_color(s.color_index))


func _human_picking() -> bool:
	return not sent and super._human_picking()


func _submit(p: int, action: Dictionary) -> void:
	super._submit(p, action)
	if Session.is_client():
		sent = true
		_refresh_detail()


## Unlocked by the host's batch with our pick / ready, or once the state no
## longer waits on us (a batch of another player sent earlier is not enough).
func _on_events(events: Array[Dictionary]) -> void:
	if sent:
		var mine: Array[int] = Session.local_humans()
		var done := mine.is_empty() or not (mine[0] in Session.waiting_for())
		for ev in events:
			if int(ev.get("p", ev.get("player", -1))) in mine:
				done = true
		sent = not done
	super._on_events(events)


func _on_refused(p: int, result: CmdResult) -> void:
	if not p in Session.local_humans():
		return
	sent = false
	KitToast.show_on(self, Txt.reason(result.reason, result.reason_args), &"warning", 3.5)
	_advance()


func _on_seats_changed() -> void:
	_advance()


func _go_back() -> void:
	if intro != null:
		intro.close()
		return
	if Router.is_busy():
		return
	var message := Txt.Net.QUIT_HOST_BODY if Session.is_host() else Txt.Net.QUIT_CLIENT_BODY
	if await KitModal.confirm(self, Txt.Net.QUIT_TITLE, message, Txt.Net.PAUSE_LEAVE, Txt.UI.CANCEL, true):
		_leaving = true
		Net.leave()
		Router.go(&"main_menu")
