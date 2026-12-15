extends Node

## Board look comparison, shot 6: boots the real game (boot.tscn, demo race
## from the user args) and saves one 1280x720 screenshot at the same beat as
## the race demo's "watch" shot (a bot's reveal move in round >= 2), then
## quits. Debug tool, not player-facing.
##   tools/godot.sh res://presentation/board/board_demo_race.tscn -- --demo-race=3 --bots=2 \
##       --track=limoilou --fast --shots=/scratch --shot=/abs/6_with_ui.png


func _ready() -> void:
	var hook := Hook.new()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			hook.shot_path = arg.trim_prefix("--shot=")
	hook.name = "LookShotHook"
	get_tree().root.add_child.call_deferred(hook)
	get_tree().change_scene_to_file.call_deferred("res://ui/screens/boot.tscn")


class Hook:
	extends Node

	var shot_path := ""
	var _done := false

	func _enter_tree() -> void:
		get_tree().node_added.connect(_on_node_added)

	func _on_node_added(node: Node) -> void:
		if node is RaceScreen:
			_watch.call_deferred(node)

	func _watch(screen: RaceScreen) -> void:
		screen.director.beat_started.connect(func(ev: Dictionary) -> void: _on_beat(screen, ev))

	func _on_beat(screen: RaceScreen, ev: Dictionary) -> void:
		if _done or str(ev.get("type", "")) != "move" or str(ev.get("cause", "")) != "reveal":
			return
		if screen.beats.vm.round_number < 2:
			return
		_done = true
		await get_tree().create_timer(0.35 / 1.6).timeout
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if shot_path != "":
			var tmp := shot_path.get_base_dir() + "/.tmp_%d_%s" % [OS.get_process_id(), shot_path.get_file()]
			img.save_png(tmp)
			DirAccess.rename_absolute(tmp, shot_path)
			print("look race shot ", shot_path)
		get_tree().quit()
