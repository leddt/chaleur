extends Node
## Online events every match screen (race, garage, results) must react to:
## - the link is gone: modal, then the online lobby screen (client, host
##   lost mid-match: "Rejoindre la partie" rejoins with the same token); on
##   the results the host leaving only shows a toast;
## - host: a remote player dropped: toast + DropModal (bot now / wait), then
##   while that player is waited for, the drop bar (or the race action
##   panel) still offers to hand the car to a computer; toasts when the
##   player is back or a computer took the car over;
## - clients: other players dropping / coming back (lobby view): toasts;
## - the host sent everyone back to the lobby / started a rematch: follow.
## Add it as a child of the screen; [member hold] pauses the screen meanwhile.

signal drops_changed

const DropModal := preload("res://ui/screens/online/drop_modal.gd")
const DropBar := preload("res://ui/screens/online/drop_bar.gd")
const Routes := preload("res://ui/screens/online/online_routes.gd")

## Seat -> true while its player is disconnected (and not replaced).
var dropped: Dictionary = {}
## Called with true before the "connection lost" modal (hold the screen).
var hold: Callable
## The race is over (results screen): host leaving is not an interruption.
var race_over := false
## Host: show the drop bar (false: the screen offers the takeover itself).
var use_bar := true
var bar: DropBar
var _modals: Dictionary = {}
var _lost := false
## Tests: replaces Router navigation (route, params).
var navigate: Callable


func _ready() -> void:
	Net.failed.connect(_on_failed)
	Net.seat_dropped.connect(_on_dropped)
	Net.seat_returned.connect(_on_returned)
	Net.seat_taken_over.connect(_on_taken_over)
	Net.returned_to_lobby.connect(_on_to_lobby)
	Net.match_started.connect(_on_match_started)
	Net.lobby_changed.connect(_on_lobby)
	Session.seats_changed.connect(_on_seats_changed)
	if Net.is_client():
		_on_lobby(Net.lobby())
	elif Net.is_host():
		for seat in Net.dropped_seats():
			dropped[seat] = true
		refresh_bar.call_deferred()


func _exit_tree() -> void:
	for m: Control in _modals.values():
		if is_instance_valid(m):
			m.queue_free()
	_modals.clear()
	if Session.seats_changed.is_connected(_on_seats_changed):
		Session.seats_changed.disconnect(_on_seats_changed)


func is_dropped(p: int) -> bool:
	return dropped.has(p)


## Host: a computer takes the car of dropped seat [param seat] now.
func hand_over(seat: int) -> void:
	_close_modal(seat)
	Net.give_seat_to_bot(seat)


## Host: the drop bar lists the dropped seats waited for (no modal open).
func refresh_bar() -> void:
	if not Net.is_host() or not use_bar or not is_inside_tree():
		return
	var seats := {}
	for seat in Net.dropped_seats():
		if not _modals.has(seat) and Session.seat(seat) != null:
			seats[seat] = [_name(seat), Palette.player_color(Session.seat(seat).color_index)]
	if bar == null and not seats.is_empty():
		bar = DropBar.new()
		bar.hand_over.connect(hand_over)
		_host().add_child(bar)
	if bar != null:
		bar.show_seats(seats)


func _host() -> Node:
	return get_parent()


func _name(p: int) -> String:
	var s := Session.seat(p)
	return s.name if s != null else "?"


func _on_failed(key: String) -> void:
	if _lost or Net.is_online() or key in ["bind_failed", "handshake_failed"]:
		return
	_lost = true
	if race_over and key in ["host_lost", "host_left"]:
		KitToast.show_on(_host(), Txt.Net.HOST_LEFT, &"info", 5.0)
		return
	if hold.is_valid():
		hold.call(true)
	if key == "host_lost" and Net.last_join != "":
		var body := "%s\n%s" % [Txt.Net.error(key), Txt.Net.LOST_REJOIN_HINT]
		var rejoin: bool = await KitModal.confirm(_host(), Txt.Net.LOST_TITLE, body, Txt.Net.REJOIN, Txt.Net.LOST_BUTTON)
		_go(&"lobby", {"rejoin": true} if rejoin else {"error": key})
		return
	await KitModal.inform(_host(), Txt.Net.LOST_TITLE, Txt.Net.error(key), Txt.Net.LOST_BUTTON)
	_go(&"lobby", {"error": key})


func _on_dropped(seat: int, player_name: String, timeout_s: float) -> void:
	dropped[seat] = true
	drops_changed.emit()
	KitToast.show_on(_host(), Txt.Net.DROP_TOAST.format({"name": player_name}), &"warning", 4.0)
	_close_modal(seat)
	var s := Session.seat(seat)
	var color := Palette.player_color(s.color_index) if s != null else Look.MUSTARD
	var modal: Control = DropModal.open(_host(), seat, player_name, color, timeout_s)
	_modals[seat] = modal
	modal.connect(&"decided", func(give: bool) -> void:
		_modals.erase(seat)
		if give:
			Net.give_seat_to_bot(seat)
		else:
			Net.keep_waiting(seat)
			KitToast.show_on(_host(), Txt.Net.DROP_WAITING.format({"name": player_name}), &"info")
			refresh_bar())
	refresh_bar()


func _on_returned(seat: int) -> void:
	dropped.erase(seat)
	_close_modal(seat)
	drops_changed.emit()
	refresh_bar()
	KitToast.show_on(_host(), Txt.Net.SEAT_RETURNED.format({"name": _name(seat)}), &"success")


func _on_taken_over(seat: int) -> void:
	dropped.erase(seat)
	_close_modal(seat)
	drops_changed.emit()
	refresh_bar()
	KitToast.show_on(_host(), Txt.Net.SEAT_TAKEN_OVER.format({"name": _name(seat)}), &"info", 3.5)


## Client: who is disconnected comes with the host's lobby view.
func _on_lobby(_view: Dictionary) -> void:
	if not Net.is_client() or not Session.is_online():
		return
	var now := {}
	for seat in Net.offline_seats():
		var s := Session.seat(seat)
		if s != null and s.is_remote():
			now[seat] = true
	if now.keys() == dropped.keys():
		return
	for seat: int in now:
		if not dropped.has(seat):
			KitToast.show_on(_host(), Txt.Net.DROP_TOAST.format({"name": _name(seat)}), &"warning", 4.0)
	for seat: int in dropped:
		if not now.has(seat) and Session.seat(seat) != null and Session.seat(seat).is_remote():
			KitToast.show_on(_host(), Txt.Net.SEAT_RETURNED.format({"name": _name(seat)}), &"success")
	dropped = now
	drops_changed.emit()


## Client: a computer took a dropped car over (seat list from the host).
func _on_seats_changed() -> void:
	if not Net.is_client():
		return
	for seat: int in dropped.keys():
		if Session.seat(seat) == null or not Session.seat(seat).is_remote():
			dropped.erase(seat)
			KitToast.show_on(_host(), Txt.Net.SEAT_TAKEN_OVER.format({"name": _name(seat)}), &"info", 3.5)
			drops_changed.emit()


func _on_to_lobby() -> void:
	if _lost:
		return
	_go(&"lobby", {"notice": "host_stopped"} if Net.is_client() and not race_over else {})


func _on_match_started() -> void:
	_go(Routes.entry_route())


func _close_modal(seat: int) -> void:
	var m: Variant = _modals.get(seat)
	_modals.erase(seat)
	if m != null and is_instance_valid(m):
		(m as Control).call(&"dismiss")


func _go(route: StringName, params: Dictionary = {}) -> void:
	if navigate.is_valid():
		navigate.call(route)
		return
	var router := get_node_or_null(^"/root/Router")
	if router == null:
		return
	while bool(router.call(&"is_busy")) and is_inside_tree():
		await get_tree().process_frame
	if is_inside_tree():
		router.call(&"go", route, params)
