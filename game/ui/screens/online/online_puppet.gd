extends Node
## Debug / tests only (never in the player's UI): another online player inside
## this process, with its own Net and Session nodes. It hosts or joins over
## ENet on 127.0.0.1, can set itself ready, and plays its seat(s) with
## BotDriver (host: on the engine; client: on its viewer engine, as a remote
## player would decide from what it may see). Used by the online screenshot
## driver and the screen tests.

const NetScript := preload("res://net/net.gd")
const SessionScript := preload("res://session/session.gd")
const SaveStore := preload("res://session/save_store.gd")

var net: Node
var session: Node
## Plays its local human seat(s) when the race waits on them.
var autoplay := true
## Seconds before each decision (readable pacing in screenshots).
var think := 0.05
var _wait := INF
var _busy := false


func _init(player_name: String, color: int) -> void:
	name = "Puppet_%s" % player_name.validate_node_name()
	session = SessionScript.new()
	session.save_store = SaveStore.new("user://puppets/%s.json" % player_name.validate_filename())
	session.autosave = false
	session.auto_pump = true
	add_child(session)
	net = NetScript.new()
	net.session = session
	net.lookup_hints = false
	net.player_name = player_name
	net.color_index = color
	add_child(net)
	session.events_published.connect(func(_e: Array[Dictionary]) -> void: _busy = false)
	session.command_refused.connect(func(_p: int, _r: CmdResult) -> void: _busy = false)


func _process(delta: float) -> void:
	if not autoplay or session.match_backend() == null or not session.is_active():
		_wait = think
		return
	var waiting: Array[int] = session.waiting_for_local_humans()
	if waiting.is_empty() or _busy:
		_wait = think
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = think
	var backend: Object = session.match_backend()
	var engine: RaceEngine = backend.call(&"viewer_engine") if session.is_client() else backend.get(&"engine")
	if engine == null:
		return
	var p := waiting[0]
	var r: CmdResult = session.submit(p, BotDriver.decide(engine, p))
	_busy = r.ok and r.reason == &"sent"


func set_ready(on: bool = true) -> void:
	net.call(&"set_ready", on)


func leave() -> void:
	net.call(&"leave")
