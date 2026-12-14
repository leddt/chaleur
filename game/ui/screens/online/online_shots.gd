extends Node
## Screenshot driver of online play (debug tool, not player-facing):
##   xvfb-run -a -s "-screen 0 1280x720x24" tools/godot.sh --rendering-driver opengl3 \
##       res://ui/screens/online/online_shots.tscn -- --shots=/abs/dir [--only=lobby,client,host_race]
## The Net autoload plays this window's side; other players are in-process
## puppets (online_puppet.gd) over ENet on 127.0.0.1. No UPnP / IP lookup:
## the share addresses shown are documentation examples.

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const Puppet := preload("res://ui/screens/online/online_puppet.gd")
const ShotsRace := preload("res://ui/screens/online/online_shots_race.gd")

var dir := ""
var only: PackedStringArray = []
var puppets: Array[Puppet] = []
var port := 47000 + randi() % 800


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			dir = arg.trim_prefix("--shots=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	if dir == "":
		push_error("online_shots: pass -- --shots=DIR")
		get_tree().quit(1)
		return
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	tree.current_scene = null
	Session.autosave = false
	Net.lookup_hints = false
	Net.drop_timeout = 30.0
	get_window().size = Vector2i(1280, 720)
	await wait(0.3)
	if want("lobby"):
		await _entry_shots()
		await _host_shots()
	if want("client"):
		await _client_shots()
	if want("race"):
		await ShotsRace.run(self)
	cleanup()
	print("online_shots: done → ", dir)
	tree.quit()


func _entry_shots() -> void:
	await open(&"lobby")
	await shot("01_lobby_entry")
	var screen := lobby()
	screen.join_game("pas un code !")
	await wait(0.3)
	await shot("02_lobby_error_address")
	await open(&"lobby", {"error": "version_mismatch"})
	await shot("03_lobby_error_version")
	await open(&"lobby", {"error": "lobby_full"})
	await shot("04_lobby_error_full")
	await open(&"lobby", {"error": "host_lost"})
	await shot("05_lobby_error_host_left")
	lobby().show_busy(Txt.Net.CONNECTING_TITLE)
	lobby().busy.show_state(Txt.Net.CONNECTING_TITLE, Txt.Net.status("nat_punch"))
	await wait(0.6)
	await shot("06_lobby_connecting")
	lobby().cancel()


func _host_shots() -> void:
	await open(&"lobby")
	var screen := lobby()
	screen.entry.name_edit.text = "Léa"
	screen.host_game(false, "", port)
	await wait(0.3)
	Net.lan_ips = PackedStringArray(["192.168.1.42"])
	Net.public_ip = "203.0.113.7"
	Net.hints_changed.emit()
	Net.set_seats([SeatInfo.human("Léa", 0), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE),
			SeatInfo.make("", 0, SeatInfo.Kind.REMOTE), SeatInfo.bot("Hugo", 3, SeatInfo.AGGRESSIVE)] as Array[SeatInfo])
	await shot("07_lobby_host_empty")
	var max_p := await join("Max", 1, port)
	await join("Zoé", 2, port)
	max_p.set_ready(true)
	await wait(0.6)
	await shot("08_lobby_host_waiting_ready")
	screen.room.refresh(Net.lobby(), 0, {"code": "noray.example.org:Ab3xYz"}, "", Net.lobby_track())
	await shot("09_lobby_host_share_code")
	puppets[1].set_ready(true)
	Net.set_race("orsainville", 2, {"enabled": true, "regular": true, "advanced": false, "quick_start": false})
	await wait(0.6)
	await shot("10_lobby_host_all_ready")
	# Everything the local setup has: a second human on this device, levels,
	# handicaps, card sets — and the same screen at 1920×1080.
	Net.set_seats([SeatInfo.human("Léa", 0), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE),
			SeatInfo.make("", 0, SeatInfo.Kind.REMOTE), SeatInfo.bot("Hugo", 3, SeatInfo.AGGRESSIVE),
			SeatInfo.human("Inès", 4), SeatInfo.bot("Noah", 5, SeatInfo.PRUDENT)] as Array[SeatInfo],
			[0, 1, 0, 0, 0, 2] as Array[int])
	Net.set_race("orsainville", 2, {"enabled": true, "regular": true, "advanced": true, "quick_start": false})
	await wait(0.6)
	await shot("26_lobby_host_six_seats")
	await wide_shot("28_lobby_host_wide")
	cleanup()


func _client_shots() -> void:
	var host := add_puppet("Inès", 4)
	host.net.call(&"host", port + 1)
	host.net.call(&"set_seats", [SeatInfo.human("Inès", 4), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE),
			SeatInfo.bot("Noah", 5), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE)] as Array[SeatInfo])
	host.net.call(&"set_race", "limoilou", 1, {"enabled": true, "regular": true, "advanced": false, "quick_start": true})
	await open(&"lobby")
	var screen := lobby()
	screen.entry.name_edit.text = "Léa"
	screen.entry.join_edit.text = "127.0.0.1:%d" % (port + 1)
	await screen.join_game(screen.entry.join_edit.text)
	await wait(0.5)
	await shot("11_lobby_client")
	screen.room.ready_button.button_pressed = true
	await wait(0.5)
	await shot("12_lobby_client_ready")
	# The client edits its own name and colour; the host validates and rebroadcasts.
	var me: int = Net.my_seat()
	var row: Node = screen.room.table.row(me)
	row.name_edit.text = "Léa B."
	row.name_edit.text_submitted.emit("Léa B.")
	screen.room.table.color_pressed.emit(me)
	await wait(0.6)
	await shot("27_lobby_client_identity")
	await wide_shot("29_lobby_client_wide")
	host.leave()
	await wait(0.6)
	await shot("13_lobby_client_host_left")
	cleanup()


# --- Helpers (also used by online_shots_race.gd) -------------------------------------

func add_puppet(player_name: String, color: int) -> Puppet:
	var p := Puppet.new(player_name, color)
	add_child(p)
	puppets.append(p)
	return p


## A puppet that joins the Net autoload's lobby on [param p_port].
func join(player_name: String, color: int, p_port: int) -> Puppet:
	var p := add_puppet(player_name, color)
	await p.net.call(&"join", "127.0.0.1", p_port)
	return p


func cleanup() -> void:
	for p in puppets:
		p.leave()
		p.queue_free()
	puppets.clear()
	Net.leave()


func lobby() -> Node:
	return get_tree().current_scene


func want(key: String) -> bool:
	return only.is_empty() or key in only


func open(route: StringName, params: Dictionary = {}, settle: float = 0.8) -> void:
	while Router.is_busy():
		await get_tree().process_frame
	if not await Router.go(route, params):
		push_error("online_shots: cannot open " + route)
	await wait(settle)


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## The current screen at 1920×1080 (same 16:9 layout, scaled), then back to 1280×720.
func wide_shot(file_name: String) -> void:
	get_window().size = Vector2i(1920, 1080)
	await wait(0.4)
	await shot(file_name)
	get_window().size = Vector2i(1280, 720)
	await wait(0.3)


func shot(file_name: String) -> void:
	var path := dir.path_join(file_name + ".png")
	await Ui.screenshot(self, path)
	print("shot ", path)
