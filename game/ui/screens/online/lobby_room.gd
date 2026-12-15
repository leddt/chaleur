extends VBoxContainer
## The lobby itself (host and clients), on the local setup's frame and
## components (DESIGN §17, setup_layout.gd): CIRCUIT and MODULE GARAGE on
## the left (host edits, clients read), the invitation (lobby_invite.gd) and
## the driver table with its footer on the right (« Lancer la course » with
## the reason when disabled, or the « Prêt pour le départ » toggle). The host
## edits its seats (name, colour, type, level, handicap, remove / kick); a
## client its own name and colour. Widgets only: lobby.gd makes the Net calls.

signal start_pressed
signal ready_toggled(on: bool)
signal leave_pressed
signal seats_requested(seats: Array[SeatInfo], handicaps: Array[int])
signal race_changed(track_id: String, laps: int, garage: Dictionary)
signal kick_requested(index: int)
## This device's own seat got a new name / colour (host: also in seats_requested).
signal identity_changed(player_name: String, color: int)
## Client: a lobby view shows the identity we sent (the host accepted it).
signal identity_confirmed(player_name: String, color: int)
signal copied(text: String)

const Logic := preload("res://ui/screens/online/lobby_logic.gd")
const Seats := preload("res://ui/screens/online/lobby_seats.gd")
const Invite := preload("res://ui/screens/online/lobby_invite.gd")
const Layout := preload("res://ui/screens/common/setup_layout.gd")
const CircuitPanel := preload("res://ui/screens/common/circuit_panel.gd")
const CoursePanel := preload("res://ui/screens/common/course_panel.gd")
const DriverTable := preload("res://ui/screens/common/driver_table.gd")
const SetupFooter := preload("res://ui/screens/common/setup_footer.gd")
const NetProtocol := preload("res://net/net_protocol.gd")

var is_host := false
var view: Dictionary = {}
var me := -1
var circuit: CircuitPanel
var course: CoursePanel
var invite: Invite
var table: DriverTable
var footer: SetupFooter
var start_button: KitButton
var ready_button: KitButton
## The invitation's big line (share code, address, connection status).
var code_label: Label
## Client: own identity sent but not yet in a lobby view ({} = none): a
## quick rename then recolour must not send the old name back. Kept until a
## view shows it (accepted) or the host refuses it (clear_pending).
var _pending: Dictionary = {}


## Builds the widgets for a host or a client (once).
func build(host: bool) -> void:
	is_host = host
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var cols := Layout.columns(self)
	circuit = CircuitPanel.new()
	circuit.build(host, false)
	circuit.track_picked.connect(_on_track_picked)
	circuit.laps_picked.connect(func(laps: int) -> void: race_changed.emit(_track_id(), laps, _garage()))
	cols[0].add_child(circuit)
	course = CoursePanel.new()
	course.build(host)
	course.changed.connect(func(_m: String, _r: bool, _a: bool) -> void:
		race_changed.emit(_track_id(), Logic.laps_of(view), _garage()))
	cols[0].add_child(course)
	invite = Invite.new()
	invite.build(host)
	invite.copied.connect(func(text: String) -> void: copied.emit(text))
	code_label = invite.code_label
	cols[1].add_child(invite)
	table = DriverTable.new()
	var add_kinds: Array[String] = []
	if host:
		add_kinds.assign(["human", "bot", "remote"])
	table.build(add_kinds, true, host)
	_connect_table()
	var leave := KitButton.make(Txt.Net.LEAVE, KitButton.Variant.GHOST, &"arrow_left")
	leave.pressed.connect(func() -> void: leave_pressed.emit())
	footer = SetupFooter.new()
	footer.build(_primary(), leave)
	cols[1].add_child(Layout.drivers_panel(table, footer))


func _primary() -> KitButton:
	if is_host:
		start_button = KitButton.make(Txt.Net.START, KitButton.Variant.PRIMARY, &"flag", "Entrée")
		start_button.pressed.connect(func() -> void: start_pressed.emit())
		return start_button
	ready_button = KitButton.make(Txt.Net.READY_ON, KitButton.Variant.PRIMARY, &"check", "Entrée")
	ready_button.toggle_mode = true
	ready_button.toggled.connect(func(on: bool) -> void: ready_toggled.emit(on))
	return ready_button


## Re-reads a lobby view (Net.lobby()) and the share hints; [param track]
## = Net.lobby_track() (the preview; player tracks come from the view).
func refresh(p_view: Dictionary, p_me: int, hints: Dictionary, status_text: String, track: TrackModel = null) -> void:
	view = p_view
	me = p_me
	var own := _seat(me)
	if not _pending.is_empty() and _pending.get("name") == own.get("name") and _pending.get("color") == own.get("color_index"):
		_pending = {}
		identity_confirmed.emit(str(own["name"]), int(own["color_index"]))
	invite.refresh(hints, status_text, not _has_open_seat())
	var laps := Logic.laps_of(view)
	var shown := Logic.track_display(view, track, laps)
	circuit.show_track(str(shown["id"]), str(shown["name"]), bool(shown["builtin"]), str(shown["stats"]), track)
	circuit.set_laps(laps)
	var garage: Dictionary = view.get("garage", {})
	course.show_state(Logic.garage_mode(garage), bool(garage.get("regular", true)), bool(garage.get("advanced", false)))
	var seats: Array = view.get("seats", [])
	var colors: Array[int] = []
	for s: Dictionary in seats:
		if not bool(s.get("open", false)):
			colors.append(int(s.get("color_index", 0)))
	circuit.set_cars(colors)
	table.show_rows(Seats.rows(view, me, is_host), "" if seats.size() < Seats.MAX_SEATS else Txt.Net.ADD_FULL)
	_refresh_footer()


## Client: an identity is on its way to the host.
func has_pending() -> bool:
	return not _pending.is_empty()


## Client: the host refused our identity (its view shows the old one).
func clear_pending() -> void:
	_pending = {}


## A remote seat still waits for a player.
func _has_open_seat() -> bool:
	for s: Dictionary in view.get("seats", []):
		if bool(s.get("open", false)):
			return true
	return false


func _refresh_footer() -> void:
	if is_host:
		var why := Logic.start_blocker(view)
		start_button.set_disabled_reason(why)
		footer.set_status(why if why != "" else Txt.Net.ALL_READY, &"warning" if why != "" else &"check",
				Look.WARNING if why != "" else Look.SUCCESS)
		return
	var seats: Array = view.get("seats", [])
	var is_ready := me >= 0 and me < seats.size() and bool((seats[me] as Dictionary).get("ready", false))
	ready_button.set_pressed_no_signal(is_ready)
	ready_button.text = Txt.Net.READY_ON if not is_ready else Txt.Net.READY_OFF
	ready_button.icon_name = &"check" if not is_ready else &"cross"
	if is_ready:
		footer.set_status(Txt.Net.CLIENT_READY, &"check", Look.SUCCESS)
	else:
		footer.set_status(Txt.Net.CLIENT_NOT_READY, &"info", Look.TEXT_MUTED)


func _connect_table() -> void:
	table.name_committed.connect(_on_name)
	table.color_pressed.connect(_on_color)
	table.kind_pressed.connect(func(i: int) -> void: _request(Seats.with_kind_toggled(view, i)))
	table.level_picked.connect(func(i: int, v: int) -> void: _request(Seats.with_level(view, i, v)))
	table.handicap_picked.connect(func(i: int, v: int) -> void:
		var h := Seats.with_handicap(view, i, v)
		if not h.is_empty():
			seats_requested.emit(Seats.seats_of(view), h))
	table.remove_pressed.connect(func(i: int) -> void: _request(Seats.without(view, i), i))
	table.kick_pressed.connect(func(i: int) -> void: kick_requested.emit(i))
	table.add_pressed.connect(func(kind: String) -> void: _request(Seats.with_seat(view, kind)))


## Host: [param seats] with the current handicaps (minus seat [param removed]).
func _request(seats: Array[SeatInfo], removed: int = -1) -> void:
	if seats.is_empty():
		return
	var handicaps := Seats.handicaps_of(view)
	if removed >= 0 and removed < handicaps.size():
		handicaps.remove_at(removed)
	handicaps.resize(seats.size())
	seats_requested.emit(seats, handicaps)


func _seat(i: int) -> Dictionary:
	var seats: Array = view.get("seats", [])
	return seats[i] if i >= 0 and i < seats.size() else {}


func _on_name(i: int, text: String) -> void:
	var clean := text.strip_edges()
	var seat := _seat(i)
	if clean == str(seat.get("name", "")):
		return
	if clean == "":
		table.show_rows(Seats.rows(view, me, is_host))   # back to the current name
		return
	if is_host:
		_request(Seats.with_name(view, i, clean))
	if i == me:
		_send_identity(clean.left(14), int(_pending.get("color", seat.get("color_index", 0))))


func _on_color(i: int) -> void:
	var color := Seats.next_color(view, i, int(_pending.get("color", -1)) if i == me else -1)
	if is_host:
		_request(Seats.with_next_color(view, i))
	if i == me:
		_send_identity(str(_pending.get("name", _seat(i).get("name", ""))), color)


func _send_identity(player_name: String, color: int) -> void:
	# The host's own seat is in its view at once (seats_requested): no wait.
	if not is_host:
		_pending = {"name": NetProtocol.clean_name(player_name), "color": color}
	identity_changed.emit(player_name, color)


## Host: a track from the picker dialog, at its default laps.
func _on_track_picked(track_id: String) -> void:
	var info := TrackLibrary.info(track_id)
	if info != null:
		race_changed.emit(info.id, clampi(info.default_laps, 1, 3), _garage())


func _track_id() -> String:
	return str(view.get("track_id", ""))


func _garage() -> Dictionary:
	return Logic.garage_of(course.mode, course.regular, course.advanced)
