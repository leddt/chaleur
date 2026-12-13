extends Node
## Online side of the race screen (only added when Session.is_online()):
## - client: after a submit that returned &"sent", input stays locked
##   ("Envoi à l'hôte…") until the host's batch with our event, a refusal
##   (toast with the Txt reason) or a timeout (then a resync is asked);
## - "En attente de Léa…" in the action panel and the step tracker while the
##   race waits on remote players (after our own plan: "Modifier" stays);
## - seat changes (a computer took over, the player is back): standings
##   icons, bots pumped; dropped players dimmed (OnlineWatch, host modal).

const OnlineWatch := preload("res://ui/screens/online/online_watch.gd")
const R := preload("res://ui/text/txt_race.gd")
const SEND_TIMEOUT := 8.0

var screen: RaceScreen
var watch: OnlineWatch
## A command was sent to the host and its verdict has not arrived yet.
var awaiting := false
## The command in flight is an "unplan" (done once we wait on ourselves again).
var _unplanning := false
var _waited := 0.0


## Adds the online helper to [param p_screen] (null when offline).
static func attach(p_screen: RaceScreen) -> Node:
	if not Session.is_online():
		return null
	var node: Node = load("res://ui/screens/race_online.gd").new()
	node.set(&"screen", p_screen)
	p_screen.add_child(node)
	return node


func _ready() -> void:
	watch = OnlineWatch.new()
	watch.hold = _hold
	watch.use_bar = false  # the action panel offers the takeover (show_watching)
	add_child(watch)
	watch.drops_changed.connect(_on_drops_changed)
	screen.plan.submitted.connect(func(_p: int, _c: Array[String]) -> void: _on_sent())
	screen.plan.withdrawn.connect(func(_p: int) -> void: _on_sent(true))
	screen.resolve.acted.connect(func(_p: int, _c: Dictionary) -> void: _on_sent())
	Session.events_published.connect(_on_events)
	Session.command_refused.connect(_on_refused)
	Session.seats_changed.connect(_on_seats_changed)


func _exit_tree() -> void:
	for sig: Signal in [Session.events_published, Session.command_refused, Session.seats_changed]:
		for c: Dictionary in sig.get_connections():
			if (c["callable"] as Callable).get_object() == self:
				sig.disconnect(c["callable"])


func _process(delta: float) -> void:
	if not awaiting:
		return
	_waited += delta
	if _waited >= SEND_TIMEOUT:
		awaiting = false
		var backend: Object = Session.match_backend()
		if backend != null and backend.has_method(&"request_resync"):
			backend.call(&"request_resync")
		screen.flow.advance()


## The local human (client device) this screen plays for.
func me() -> int:
	var humans := Session.local_humans()
	return humans[0] if humans.size() == 1 else -1


## Remote players the race waits on (never this device's seats or bots).
func waiting_remote() -> Array[int]:
	var out: Array[int] = []
	for p in Session.waiting_for():
		var s := Session.seat(p)
		if s != null and s.is_remote():
			out.append(p)
	return out


## Action panel while nobody on this device can act. True when handled
## (sending, or waiting on remote players); false: the offline text applies.
func show_watching() -> bool:
	var hud := screen.hud
	if awaiting:
		hud.action.show_header("", Txt.Net.SENDING_TITLE, Txt.Net.SENDING_HINT, Look.INFO)
		return true
	var remote := waiting_remote()
	if remote.is_empty():
		return false
	var names: Array[String] = []
	var offline: Array[int] = []
	var offline_names: Array[String] = []
	for p in remote:
		names.append(screen.name_of(p))
		if watch.is_dropped(p):
			offline.append(p)
			offline_names.append(screen.name_of(p))
	var text := Txt.Net.waiting_remote(names)
	var color: Color = screen.color_of(remote[0]) if remote.size() == 1 else Look.MUSTARD
	var planned := Session.phase() == RacePhase.PLAN and me() >= 0 and not (me() in Session.waiting_for())
	var title := Txt.Net.PLAN_SENT_TITLE if planned else text
	var hint := text if planned else Txt.Net.REMOTE_HINT
	if not offline.is_empty():
		title = Txt.Net.offline_title(offline_names)
		hint = Txt.Net.OFFLINE_HOST_HINT if Session.is_host() else Txt.Net.OFFLINE_CLIENT_HINT
	hud.action.show_header(R.PLAN_EYEBROW if Session.phase() == RacePhase.PLAN else "", title, hint, color)
	var can_unplan := planned and bool(Session.options(me()).get("actions", {}).get("unplan", {}).get("ok", false))
	if Session.is_host() and not offline.is_empty():
		hud.action.set_primary(Txt.Net.DROP_HAND_OVER, watch.hand_over.bind(offline[0]), "", &"bot")
		if can_unplan:
			hud.action.set_secondary(R.PLAN_UNDO, _unplan, &"arrow_left")
	elif can_unplan:
		hud.action.set_primary(R.PLAN_UNDO, _unplan, "", &"arrow_left")
	hud.top_bar.tracker.set_actor(text, color)
	return true


## Director busy again: the tracker names the acting player, not the wait.
func on_busy() -> void:
	var a: int = screen.beats.vm.active
	if Session.phase() == RacePhase.RESOLVE and a >= 0:
		screen.hud.top_bar.tracker.set_actor(screen.name_of(a), screen.color_of(a))
	elif Session.phase() == RacePhase.PLAN:
		screen.hud.top_bar.tracker.set_actor("")


## Standings icons from Session.seats (bot takeover, player back) + drops.
func refresh_seats() -> void:
	for p in Session.seats.size():
		var s: SeatInfo = Session.seats[p]
		var kind: StringName = &"bot" if s.is_bot() else (&"network" if s.is_remote() else &"human")
		screen.hud.standings.set_dropped(p, watch.is_dropped(p) and s.is_remote(), kind, Txt.Net.DROP_BADGE)


func _unplan() -> void:
	screen.plan.player = me()
	screen.plan.unplan()


func _on_sent(unplan: bool = false) -> void:
	if Session.is_client():
		awaiting = true
		_unplanning = unplan
		_waited = 0.0
		show_watching()


## Done when the host's batch carries an event of ours, or when the state
## shows our command applied: no longer waited on (or, after an unplan,
## waited on again). A batch of another player sent earlier is not enough.
func _on_events(events: Array[Dictionary]) -> void:
	if not awaiting:
		return
	var mine := me()
	var done := (mine in Session.waiting_for()) == _unplanning
	for ev in events:
		if int(ev.get("p", ev.get("player", -1))) == mine:
			done = true
	if done:
		awaiting = false
		screen.flow.advance.call_deferred()


func _on_refused(p: int, result: CmdResult) -> void:
	if p != me():
		return
	awaiting = false
	KitToast.show_on(screen.hud, Txt.reason(result.reason, result.reason_args), &"warning", 3.5)
	screen.flow.advance()


func _on_drops_changed() -> void:
	refresh_seats()
	if not screen.director.is_busy():
		screen.flow.advance.call_deferred()


func _on_seats_changed() -> void:
	refresh_seats()
	screen.flow.advance.call_deferred()


func _hold(on: bool) -> void:
	screen.director.held = on
	screen.flow.held = on
