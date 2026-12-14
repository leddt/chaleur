extends "res://ui/screens/common/screen_base.gd"
## Online lobby (DESIGN §8): pick a name and colour, then host (relay code or
## direct IP) or join (code or address); a clear connecting state with
## "Annuler" and French errors; then the lobby room (lobby_room.gd) until
## Net.match_started opens the match. Talks to the Net autoload only.
## Route params: {"error": key} shows that Net error on the first view;
## {"rejoin": true} joins Net.last_join again at once (connection lost mid-
## match); {"notice": "host_stopped"}: the host stopped the race (toast).

const Entry := preload("res://ui/screens/online/lobby_entry.gd")
const Room := preload("res://ui/screens/online/lobby_room.gd")
const Busy := preload("res://ui/screens/online/lobby_busy.gd")
const Logic := preload("res://ui/screens/online/lobby_logic.gd")
const Routes := preload("res://ui/screens/online/online_routes.gd")
## Failures after the player was in a lobby or a match.
const LOST_KEYS: Array[String] = ["host_lost", "host_left", "kicked", "noray_lost", "bad_message"]

var entry: Entry
var busy: Busy
var room: Room
## "entry" | "busy" | "room".
var state := ""
var _room_host := false


func _build() -> void:
	set_header(Txt.UI.MENU_ONLINE, Txt.UI.LOBBY_EYEBROW)
	music_context = &"lobby"
	Routes.ensure()
	entry = Entry.new()
	var me := Logic.default_identity(Net.player_name, Net.color_index, Settings.last_seats, Settings.online_identity)
	entry.setup(str(me["name"]), int(me["color"]), Settings.noray_server)
	entry.host_requested.connect(host_game)
	entry.join_requested.connect(join_game)
	body.add_child(entry)
	busy = Busy.new()
	busy.cancel_pressed.connect(cancel)
	body.add_child(busy)
	Net.failed.connect(_on_failed)
	Net.status_changed.connect(_on_status)
	Net.lobby_changed.connect(func(_view: Dictionary) -> void: refresh_room())
	Net.hints_changed.connect(refresh_room)
	Net.match_started.connect(_on_match_started)
	Net.left.connect(_on_left)
	var params := route_params()
	var error := str(params.get("error", ""))
	if Net.is_online() and (Net.is_host() or Net.my_seat() >= 0):
		show_room()
		if str(params.get("notice", "")) == "host_stopped":
			(func() -> void: KitToast.show_on(self, Txt.Net.HOST_STOPPED, &"info", 5.0)).call_deferred()
	elif bool(params.get("rejoin", false)) and Net.last_join != "":
		show_entry("")
		join_game.call_deferred(Net.last_join)
	else:
		show_entry(Txt.Net.error(error) if error != "" else "", error)


func _entered() -> void:
	if state == "entry":
		entry.join_edit.grab_focus.call_deferred()


# --- Actions -----------------------------------------------------------------------

## "Créer la partie": relay (noray server) or direct (port).
func host_game(relay: bool, server: String, port: int) -> void:
	if not _apply_identity():
		return
	show_busy(Txt.Net.HOSTING_TITLE)
	if relay:
		if server != "":
			Settings.noray_server = server
		var ns := Logic.noray_server(server)
		if await Net.host_noray(str(ns["host"]), int(ns["port"])) != OK:
			return
	elif Net.host(port) != OK:
		return
	if not is_inside_tree():
		return
	var first := TrackLibrary.list_builtin(true)   # built-ins first, as in the picker
	if not first.is_empty():
		Net.set_race(first[0].id, clampi(first[0].default_laps, 1, 3), Logic.garage_of("off"))
	show_room()


## "Rejoindre": a share code `server:code` or an address `ip[:port]`.
func join_game(text: String) -> void:
	if not _apply_identity():
		return
	var target := Logic.join_target(text)
	if not target.is_empty():
		Net.last_join = text.strip_edges()
	if target.is_empty():
		entry.show_error(Txt.Net.JOIN_EMPTY if text.strip_edges() == "" else Txt.Net.error("address_invalid"))
		return
	show_busy(Txt.Net.CONNECTING_TITLE)
	var err: Error
	if target["kind"] == "noray":
		err = await Net.join_noray(str(target["code"]), int(target["port"]))
	else:
		err = await Net.join(str(target["address"]), int(target["port"]))
	if err == OK and is_inside_tree():
		show_room()


## "Annuler" while connecting.
func cancel() -> void:
	Net.leave()
	show_entry("")


## First view; [param error] (French) in the banner, titled for [param key].
func show_entry(error: String, key: String = "") -> void:
	state = "entry"
	if entry.join_edit.text.strip_edges() == "":
		entry.join_edit.text = Net.last_join
	entry.visible = true
	busy.visible = false
	if room != null:
		room.visible = false
	entry.show_error(error, Txt.Net.LOST_TITLE if key in LOST_KEYS else Txt.Net.ERROR_TITLE)


func show_busy(title: String) -> void:
	state = "busy"
	entry.visible = false
	busy.visible = true
	if room != null:
		room.visible = false
	busy.show_state(title, Txt.Net.status(Net.status))


func show_room() -> void:
	state = "room"
	if room == null or _room_host != Net.is_host():
		if room != null:
			room.queue_free()
		_room_host = Net.is_host()
		room = Room.new()
		room.build(_room_host)
		room.start_pressed.connect(start)
		room.ready_toggled.connect(Net.set_ready)
		room.leave_pressed.connect(leave)
		room.seats_requested.connect(_on_seats)
		room.race_changed.connect(_on_race_changed)
		room.kick_requested.connect(kick)
		room.copied.connect(func(_text: String) -> void: KitToast.show_on(self, Txt.Net.COPIED, &"success"))
		body.add_child(room)
	entry.visible = false
	busy.visible = false
	room.visible = true
	refresh_room()


func refresh_room() -> void:
	if state == "room" and room != null and Net.is_online():
		var view := Net.lobby()
		room.refresh(view, Logic.my_seat(view, Net.is_host(), Net.my_seat()), Net.hints(), Txt.Net.status(Net.status),
				Net.lobby_track())


## Host: "Lancer la course".
func start() -> void:
	var why := Net.start_match()
	if why != "":
		KitToast.show_on(self, Txt.Net.error(why), &"warning", 4.0)


## Host: removes a remote player from the lobby (Net.kick: refusal
## "kicked", ignored then dropped, cannot come back to this lobby).
func kick(i: int) -> void:
	var seats: Array = Net.lobby().get("seats", [])
	if not Net.is_host() or i < 0 or i >= seats.size():
		return
	var who := str((seats[i] as Dictionary).get("name", ""))
	if Net.kick(i):
		KitToast.show_on(self, Txt.Net.KICKED_TOAST.format({"name": who}), &"info")


## "Quitter le salon" (confirmed when others are connected).
func leave() -> void:
	if Net.is_host() and Logic.connected_players(Net.lobby()) > 0:
		if not await KitModal.confirm(self, Txt.Net.LEAVE_TITLE, Txt.Net.LEAVE_HOST_BODY, Txt.Net.LEAVE, Txt.UI.CANCEL, true):
			return
	Net.leave()
	show_entry("")


func _go_back() -> void:
	match state:
		"room":
			leave()
		"busy":
			cancel()
		_:
			if not Router.is_busy():
				Router.go(&"main_menu")


# --- Net signals ---------------------------------------------------------------------

func _on_failed(key: String) -> void:
	if key in ["bind_failed", "handshake_failed"]:
		if state == "busy":
			busy.show_state(busy.title_text(), Txt.Net.error(key))
		return
	if not Net.is_online():
		show_entry(Txt.Net.error(key), key)
	else:
		KitToast.show_on(self, Txt.Net.error(key), &"warning", 4.0)


func _on_status(key: String) -> void:
	if state == "busy":
		busy.show_state(busy.title_text(), Txt.Net.status(key))
	refresh_room()


func _on_left() -> void:
	if state == "room":
		show_entry("")


func _on_match_started() -> void:
	if not Router.is_busy():
		Router.go(Routes.entry_route())


func _on_seats(seats: Array[SeatInfo]) -> void:
	var err := Net.set_seats(seats, Logic.handicaps_of(Net.lobby()).slice(0, seats.size()))
	if err != "":
		KitToast.show_on(self, Txt.Net.error(err), &"warning", 3.5)


func _on_race_changed(track_id: String, laps: int, mode: String) -> void:
	var err := Net.set_race(track_id, laps, Logic.garage_of(mode))
	if err != "":
		KitToast.show_on(self, Txt.Tracks.error(err), &"warning", 3.5)


# --- Identity ------------------------------------------------------------------------

func _apply_identity() -> bool:
	var player_name := entry.player_name()
	if player_name == "":
		entry.show_error(Txt.Net.error("name_empty"))
		entry.name_edit.grab_focus()
		return false
	Net.player_name = player_name
	Net.color_index = entry.color_index
	Settings.online_identity = {"name": player_name, "color": entry.color_index}
	return true
