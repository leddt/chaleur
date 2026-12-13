extends GutTest
## Track choice on the race preparation screens: the local setup takes any
## playable track (player tracks included, drafts refused) with its badge,
## and the online lobby shows the host's player track to a client that does
## not have the file (name, « Perso » badge, preview from the lobby view).

const SetupScene := preload("res://ui/screens/setup.tscn")
const LobbyScene := preload("res://ui/screens/lobby.tscn")
const Puppet := preload("res://ui/screens/online/online_puppet.gd")
const Logic := preload("res://ui/screens/online/lobby_logic.gd")
const SCRATCH := "user://test_tracks_choice"

var _nodes: Array[Node] = []
var _port := 0


func before_each() -> void:
	_wipe()
	TrackLibrary.user_dir = SCRATCH
	TrackLibrary.clear_cache()
	_port = 46900 + randi() % 900
	Net.lookup_hints = false


func after_each() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			if n is Puppet:
				(n as Puppet).leave()
			n.queue_free()
	_nodes.clear()
	Net.leave()
	TrackLibrary.user_dir = TrackLibrary.USER_DIR
	TrackLibrary.clear_cache()
	_wipe()
	await wait_physics_frames(2)


func _wipe() -> void:
	if DirAccess.dir_exists_absolute(SCRATCH):
		for f in DirAccess.get_files_at(SCRATCH):
			DirAccess.remove_absolute("%s/%s" % [SCRATCH, f])
		DirAccess.remove_absolute(SCRATCH)


func _add(n: Node) -> Node:
	add_child(n)
	_nodes.append(n)
	return n


func _texts(root: Node) -> Array:
	return root.find_children("*", "Label", true, false).map(func(n: Node) -> String: return (n as Label).text)


func test_setup_picks_a_player_track() -> void:
	var mine := TrackLibrary.duplicate_track("orsainville", "Ma piste")
	var draft := TrackLibrary.save_user(TrackDocument.create_default().to_dict(), "Brouillon")
	var screen: Node = _add(SetupScene.instantiate())
	await wait_physics_frames(2)
	assert_eq(screen.model.track_id, "limoilou", "first built-in by default")
	assert_has(_texts(screen.track_field), Txt.Tracks.BADGE_BUILTIN.to_upper())
	assert_false(screen.choose_track(draft), "drafts cannot be raced")
	assert_true(screen.choose_track(mine))
	assert_eq(screen.model.track_id, mine)
	assert_eq(screen.track_field.name_label.text, "Ma piste")
	assert_has(_texts(screen.track_field), Txt.Tracks.BADGE_USER.to_upper())
	assert_eq(screen.preview.current_model().id, mine)
	assert_eq(screen.start_button.disabled_reason(), "")


func test_setup_route_param_preselects() -> void:
	var mine := TrackLibrary.duplicate_track("limoilou", "Autre")
	Router._params = {"track_id": mine}
	var screen: Node = _add(SetupScene.instantiate())
	await wait_physics_frames(2)
	Router._params = {}
	assert_eq(screen.model.track_id, mine)


func test_lobby_display_from_the_view_only() -> void:
	var view := {"track_id": "user:inconnue", "track_name": "Piste de l'hôte", "track_builtin": false,
			"laps": 0, "track_doc": {"default_laps": 3}}
	assert_eq(Logic.laps_of(view), 3)
	var shown := Logic.track_display(view, null, 3)
	assert_eq(shown["name"], "Piste de l'hôte")
	assert_false(shown["builtin"])
	assert_eq(shown["stats"], "")
	var lim := TrackLibrary.load("limoilou")
	shown = Logic.track_display({"track_id": "limoilou", "track_name": "Limoilou", "track_builtin": true}, lim, 2)
	assert_true(shown["builtin"])
	assert_eq(shown["stats"], Txt.Tracks.stats_line(lim.space_count(), lim.corners().size(), 2))


func test_lobby_client_sees_the_hosts_player_track() -> void:
	var mine := TrackLibrary.duplicate_track("orsainville", "Circuit de Max")
	var host: Puppet = _add(Puppet.new("Max", 1))
	assert_eq(host.net.host(_port), OK)
	host.net.set_seats([SeatInfo.human("Max", 1), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE)] as Array[SeatInfo])
	assert_eq(host.net.set_race(mine, 1, {"enabled": false}), "")
	DirAccess.remove_absolute(TrackLibrary.path_for(mine))
	TrackLibrary.clear_cache()
	var screen: Node = _add(LobbyScene.instantiate())
	await wait_physics_frames(2)
	screen.entry.name_edit.text = "Léa"
	await screen.join_game("127.0.0.1:%d" % _port)
	await wait_until(func() -> bool: return str(Net.lobby().get("track_id", "")) == mine, 3.0)
	screen.refresh_room()
	var panel = screen.room.race_panel
	assert_false(panel.track_field.change_button.visible, "clients cannot change the track")
	assert_eq(panel.track_field.name_label.text, "Circuit de Max")
	assert_has(_texts(panel.track_field), Txt.Tracks.BADGE_USER.to_upper())
	assert_string_contains(panel.track_field.name_label.tooltip_text, Txt.Tracks.FROM_HOST_TOOLTIP)
	assert_not_null(panel.preview.current_model(), "previewed from the lobby document")
	assert_eq(panel.preview.current_model().name, "Circuit de Max")
	assert_string_contains(panel.summary.text, "Circuit de Max")


func test_lobby_host_changes_track_through_the_picker_signal() -> void:
	var mine := TrackLibrary.duplicate_track("limoilou", "Piste locale")
	var screen: Node = _add(LobbyScene.instantiate())
	await wait_physics_frames(2)
	screen.entry.name_edit.text = "Léa"
	screen.host_game(false, "", _port)
	var panel = screen.room.race_panel
	assert_true(panel.track_field.change_button.visible)
	assert_false(panel.track_field.allow_create, "no editor detour from the lobby")
	panel.track_field.track_picked.emit(mine)
	assert_eq(Net.lobby()["track_id"], mine)
	assert_false(bool(Net.lobby()["track_builtin"]))
	assert_true(Net.lobby().has("track_doc"))
	screen.refresh_room()
	assert_eq(panel.track_field.name_label.text, "Piste locale")
	assert_eq(panel.preview.current_model().id, mine)
