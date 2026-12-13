extends Node
## Screenshot driver of the track picker / manager (debug tool, not player-facing):
##   xvfb-run -a -s "-screen 0 1280x720x24" tools/godot.sh --rendering-driver opengl3 \
##       res://ui/screens/common/tracks_shots.tscn -- --shots=/abs/dir
## Player tracks are written to a scratch folder (user://shots_tracks, wiped
## before and after): the real user://tracks is never touched. Built-ins are
## shown read-only (as in an exported game).

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const Actions := preload("res://ui/screens/common/tracks_actions.gd")
const Puppet := preload("res://ui/screens/online/online_puppet.gd")
const SCRATCH := "user://shots_tracks"
const TrackIndex := preload("res://track/track_index.gd")

var dir := ""
var port := 47900 + randi() % 80


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			dir = arg.trim_prefix("--shots=")
	if dir == "":
		push_error("tracks_shots: pass -- --shots=DIR")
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
	_wipe()
	TrackLibrary.user_dir = SCRATCH
	TrackIndex.path = SCRATCH + "_index.cfg"
	TrackLibrary.builtin_writable_override = false
	TrackLibrary.clear_cache()
	Actions.editor_available_override = true
	get_window().size = Vector2i(1280, 720)
	await _wait(0.3)
	await _open(&"tracks")
	await shot("01_manager_empty_user_group")
	var ids := _make_tracks()
	await _open(&"tracks", {"track_id": "limoilou"})
	await shot("02_manager_builtin")
	await _open(&"tracks", {"track_id": ids[0]})
	await shot("03_manager_user_track")
	await _open(&"tracks", {"track_id": ids[-1]})
	await shot("04_manager_draft_errors")
	_more_tracks()
	await _open(&"tracks", {"track_id": ids[1]})
	await shot("05_manager_many_tracks")
	_screen().picker.search.text = "nord"
	_screen().picker.search.text_changed.emit("nord")
	await _wait(0.3)
	await shot("06_manager_search")
	_screen().rename_track()
	await _wait(0.4)
	await shot("07_manager_rename_prompt")
	_close_overlays()
	await _open(&"setup", {"track_id": ids[0]})
	await shot("08_setup_user_track")
	_screen().track_field.open_picker()
	await _wait(0.5)
	await shot("09_setup_picker_dialog")
	var dialog := _dialog()
	dialog.picker.focus_selection()
	# Type-to-search: the first letter typed on a row moves to the search field.
	var key := InputEventKey.new()
	key.pressed = true
	key.unicode = "n".unicode_at(0)
	dialog.picker.row_of(dialog.picker.selected_id()).gui_input.emit(key)
	dialog.picker.search.insert_text_at_caret("ord")
	dialog.picker.search.text_changed.emit(dialog.picker.search.text)
	await _wait(0.3)
	await shot("09b_setup_picker_typed")
	_close_overlays()
	await _lobby_host(ids[0])
	await _lobby_client(ids[2])
	await _open(&"main_menu", {}, 2.5)
	await shot("13_main_menu_tracks_entry")
	Net.leave()
	TrackLibrary.user_dir = TrackLibrary.USER_DIR
	TrackLibrary.builtin_writable_override = null
	_wipe()
	DirAccess.remove_absolute(TrackIndex.path)
	TrackIndex.path = "user://track_index.cfg"
	print("tracks_shots: done → ", dir)
	tree.quit()


func _lobby_host(track_id: String) -> void:
	await _open(&"lobby")
	var screen := _screen()
	screen.entry.name_edit.text = "Léa"
	screen.host_game(false, "", port)
	await _wait(0.3)
	Net.lan_ips = PackedStringArray(["192.168.1.42"])  # documentation addresses, never the real ones
	Net.public_ip = "203.0.113.7"
	Net.hints_changed.emit()
	Net.set_seats([SeatInfo.human("Léa", 0), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE),
			SeatInfo.bot("Hugo", 3, SeatInfo.AGGRESSIVE)] as Array[SeatInfo])
	screen.call(&"_on_race_changed", track_id, 2, "off")
	await _wait(0.5)
	await shot("10_lobby_host_user_track")
	screen.room.race_panel.track_field.open_picker()
	await _wait(0.5)
	await shot("11_lobby_host_picker")
	_close_overlays()
	Net.leave()
	await _wait(0.3)


func _lobby_client(track_id: String) -> void:
	var host := Puppet.new("Inès", 4)
	add_child(host)
	host.net.call(&"host", port + 1)
	host.net.call(&"set_seats", [SeatInfo.human("Inès", 4), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE),
			SeatInfo.bot("Noah", 5)] as Array[SeatInfo])
	host.net.call(&"set_race", track_id, 1, {"enabled": false})
	# The client does not have the host's file: its preview comes from the lobby.
	DirAccess.remove_absolute(TrackLibrary.path_for(track_id))
	TrackLibrary.clear_cache()
	await _open(&"lobby")
	var screen := _screen()
	screen.entry.name_edit.text = "Léa"
	await screen.join_game("127.0.0.1:%d" % (port + 1))
	await _wait(0.8)
	await shot("12_lobby_client_host_track")
	host.leave()
	Net.leave()
	host.queue_free()
	await _wait(0.3)


## Player tracks for the shots: [mirrored Limoilou, Orsainville at night, flipped Orsainville, draft].
func _make_tracks() -> Array[String]:
	var out: Array[String] = []
	out.append(TrackLibrary.save_user(_mirrored("limoilou", true, "snow"), "Côte-Nord sous la pluie"))
	out.append(TrackLibrary.save_user(_mirrored("orsainville", false, "sand", false), "Sprint du port"))
	out.append(TrackLibrary.save_user(_mirrored("orsainville", false, "dirt"), "Vieux-Québec"))
	var draft := TrackDocument.create_default("Brouillon").to_dict()
	out.append(TrackLibrary.save_user(draft, "Brouillon"))
	return out


func _more_tracks() -> void:
	var names := ["Baie-Comeau", "Nordet", "Charlevoix", "Rimouski", "Gaspé", "Nord-Côtier", "Lévis"]
	for i in names.size():
		TrackLibrary.save_user(_mirrored(["limoilou", "orsainville"][i % 2], i % 3 == 0, TrackGround.THEMES[i % 5], i % 2 == 0), names[i])


## A built-in document mirrored on x (or y), with another ground theme.
func _mirrored(track_id: String, on_x: bool, ground: String, mirror: bool = true) -> Dictionary:
	var data := TrackLibrary.read_document(track_id)
	data["ground_theme"] = ground
	if not mirror:
		return data
	var axis := 0 if on_x else 1
	var flip := func(v: Array) -> Array:
		var c := v.duplicate()
		c[axis] = -float(c[axis])
		return c
	var key := "x" if on_x else "y"
	for p: Dictionary in data["spline"]["points"]:
		p[key] = 2000.0 - float(p[key])
		p["in"] = flip.call(p["in"])
		p["out"] = flip.call(p["out"])
	for d: Dictionary in data.get("decorations", []):
		var pos: Array = d["position"]
		pos[axis] = 2000.0 - float(pos[axis])
	return data


func _wipe() -> void:
	if DirAccess.dir_exists_absolute(SCRATCH):
		for f in DirAccess.get_files_at(SCRATCH):
			DirAccess.remove_absolute("%s/%s" % [SCRATCH, f])
		DirAccess.remove_absolute(SCRATCH)


func _dialog() -> TrackPickerDialog:
	for c in get_tree().root.get_children():
		if c is TrackPickerDialog:
			return c
	return null


func _screen() -> Node:
	return get_tree().current_scene


func _close_overlays() -> void:
	for c in get_tree().root.get_children():
		if c is TrackPickerDialog:
			(c as TrackPickerDialog).close()
		elif c.has_signal(&"decided") and c.has_method(&"submit"):
			c.call(&"_finish", "")


func _open(route: StringName, params: Dictionary = {}, settle: float = 0.8) -> void:
	_close_overlays()
	await Router.go(route, params)
	await _wait(settle)


func shot(shot_name: String) -> void:
	await Ui.screenshot(self, "%s/%s.png" % [dir, shot_name])
	print("shot ", shot_name)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
