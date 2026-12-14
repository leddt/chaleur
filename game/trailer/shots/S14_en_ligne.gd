extends "res://trailer/trailer_shot.gd"
## S14 (bars 28-29, 8 beats): online lobby, host side (Léa). Remote drivers
## are in-process puppets over ENet on 127.0.0.1 (as in online_shots.gd);
## the share addresses are the documentation ones (203.0.113.7 /
## 192.168.1.42). b1-b4: Max, Zoé, Inès, Noah turn « Prêt » one per beat;
## b6 « Lancer la course » lights up (hover), it is clicked at the end of b8
## (the cut falls on the press, before the game's fade to the race).
## Very slow push-in 1.0 → 1.03 from the top edge (only the screen margins
## leave the frame: no text is cut).
## 1 s handles: the action runs t = 1.0 .. 4.333.

const Fx := preload("res://trailer/features/features_fx.gd")
const Puppet := preload("res://ui/screens/online/online_puppet.gd")
const HANDLE := 1.0

var puppets: Array[Puppet] = []
var port := 46000 + randi() % 900


func _init() -> void:
	duration = HANDLE + 8 * 60.0 / 144.0 + HANDLE
	bpm = 144.0


func setup() -> void:
	Session.autosave = false
	Net.lookup_hints = false
	Net.drop_timeout = 30.0
	await go(&"lobby")
	var lobby := screen()
	lobby.entry.name_edit.text = "Léa"
	lobby.host_game(false, "", port)
	await wait(0.3)
	Net.lan_ips = PackedStringArray(["192.168.1.42"])  # documentation addresses only
	Net.public_ip = "203.0.113.7"
	Net.hints_changed.emit()
	Net.set_seats([SeatInfo.human("Léa", 0), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE),
			SeatInfo.make("", 0, SeatInfo.Kind.REMOTE), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE),
			SeatInfo.make("", 0, SeatInfo.Kind.REMOTE)] as Array[SeatInfo])
	Net.set_race("orsainville", 2, {"enabled": false})
	for who: Array in [["Max", 1], ["Zoé", 2], ["Inès", 4], ["Noah", 5]]:
		var p := Puppet.new(str(who[0]), int(who[1]))
		p.autoplay = false
		add_child(p)
		puppets.append(p)
		await p.net.call(&"join", "127.0.0.1", port)
	await wait(1.0)


func timeline() -> void:
	var s := screen() as Control
	Fx.ui_push(s, 1.0, 1.03, duration, Vector2(0.5, 0.0))
	for i in puppets.size():
		await at(HANDLE + beat_seconds(i) - 0.03)
		puppets[i].set_ready(true)
	await at(HANDLE + beat_seconds(5))
	var start := find_button(Txt.Net.START)
	if start != null:
		hover_at(start.get_global_rect().get_center())
		# Pressed on the last frames of b8: the edit cuts before the race fades in.
		await at(HANDLE + beat_seconds(7.6) - 0.04)
		await click(start, 0.08)
