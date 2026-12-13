extends Control

## Board showcase: every track, six cars on the grid, then moves, slipstream,
## bump, spin-out, ghost, popups and finish. Debug tool, not player-facing.
##   tools/godot.sh res://presentation/board/board_demo.tscn -- --shots=/abs/dir
## With --shots it saves PNGs at key beats and quits; otherwise it loops.

const INSETS := Vector4(230.0, 52.0, 0.0, 200.0)
## Fixed render size so screenshots do not depend on the window manager.
const STAGE_SIZE := Vector2i(1280, 720)
const HUD_COLOR := Color(0.07, 0.075, 0.09, 0.82)

## Runs a coroutine in the background so the demo can shoot mid-animation.
class Job:
	extends RefCounted

	signal finished
	var done := false

	func run(task: Callable) -> Job:
		_go(task)
		return self

	func wait() -> void:
		if not done:
			await finished

	func _go(task: Callable) -> void:
		await task.call()
		done = true
		finished.emit()


var _board: BoardView
var _stage: SubViewport
var _shots_dir := ""
var _shot_index := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots_dir = arg.trim_prefix("--shots=")
	if not _shots_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(_shots_dir)
	var container := SubViewportContainer.new()
	container.stretch = false
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(container)
	_stage = SubViewport.new()
	_stage.size = STAGE_SIZE
	container.add_child(_stage)
	var root := Control.new()
	root.size = Vector2(STAGE_SIZE)
	_stage.add_child(root)
	_board = BoardView.new()
	_board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(_board)
	_add_hud_mock(root)
	_board.set_insets(INSETS.x, INSETS.y, INSETS.z, INSETS.w)
	await _run()


func _run() -> void:
	while true:
		for info in TrackLibrary.list():
			await _showcase(TrackLibrary.load(info.id))
		if not _shots_dir.is_empty():
			get_tree().quit()
			return


func _showcase(model: TrackModel) -> void:
	_board.set_track(model)
	var rt := model.to_race_track(2)
	for i in 6:
		_board.add_car(i, CarColors.color(i), i + 1)
	var grid: Dictionary = {}
	for i in 6:
		grid[i] = rt.grid_position(i)
	_board.place_cars(grid)
	await _board.masks_settled()
	await _wait(0.8)
	await _shot(model.id, "grid_fit")
	await _board.focus_car(3)
	await _wait(0.4)
	await _shot(model.id, "grid_close")
	var first := model.corners()[0]
	# Pole car drives off; shot mid-move.
	await _board.focus_car(0)
	_board.highlight_car(0)
	var moving := Job.new().run(func() -> void: await _board.move_car(0, _range(-1, 6), [0]))
	await _wait(0.55)
	await _shot(model.id, "moving")
	await moving.wait()
	# Second car tucks in behind, previews its slipstream (+2) and takes it.
	_board.highlight_car(1)
	await _board.focus_car(1)
	await _board.move_car(1, _range(-1, 5), [0])
	_board.show_ghost(1, 7.0, 1.0)
	await _wait(0.3)
	await _shot(model.id, "ghost")
	_board.hide_ghost()
	var draft := Job.new().run(func() -> void:
		await _board.move_car(1, [6, 7], [1], 1.6, BoardView.MoveEffect.SLIPSTREAM))
	await _wait(0.3)
	await _shot(model.id, "slipstream")
	await draft.wait()
	# Blocked car behind.
	_board.highlight_car(2)
	await _board.move_car(2, _range(-2, 5), [0])
	var bump := Job.new().run(func() -> void: await _board.bump_car(2))
	await _wait(0.16)
	await _shot(model.id, "bump")
	await bump.wait()
	# Spin-out at the first corner.
	_board.highlight_car(3)
	await _board.focus_car(3)
	await _board.move_car(3, _range(-2, first.id + 2), [1], 0.6)
	var spin := Job.new().run(func() -> void: await _board.spin_out_car(3, {"progress": first.id, "spot": 1}))
	await _wait(0.7)
	await _shot(model.id, "spin")
	await spin.wait()
	await _wait(0.3)
	await _shot(model.id, "skids")
	# Corner feedback on the whole track.
	_board.clear_highlight()
	await _board.fit_all()
	var kinds := [BoardView.PopupKind.OK, BoardView.PopupKind.WARN, BoardView.PopupKind.DANGER]
	var texts := ["Limite %d · Vitesse 5 ✓", "Limite %d · Vitesse 6 → −2 Chaleur", "Limite %d · Vitesse 9 → Tête-à-queue"]
	for k in mini(3, model.corners().size()):
		var c := model.corners()[k + 1 if model.corners().size() > 3 else k]
		await _board.corner_popup(c.id, texts[k] % c.limit, kinds[k])
	await _wait(0.2)
	await _shot(model.id, "popups")
	# Finish.
	await _board.focus_car(0)
	var party := Job.new().run(func() -> void: await _board.celebrate_finish(0))
	await _wait(0.35)
	await _shot(model.id, "finish")
	await party.wait()


func _range(from_exclusive: int, to_inclusive: int) -> Array[int]:
	var out: Array[int] = []
	for p in range(from_exclusive + 1, to_inclusive + 1):
		out.append(p)
	return out


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(track_id: String, label: String) -> void:
	if _shots_dir.is_empty():
		await _wait(0.6)
		return
	await RenderingServer.frame_post_draw
	_shot_index += 1
	var path := "%s/%s_%02d_%s.png" % [_shots_dir, track_id, _shot_index, label]
	_stage.get_texture().get_image().save_png(path)


## Panels where the race HUD will sit, to check the camera respects insets.
func _add_hud_mock(root: Control) -> void:
	for r: Rect2 in [
		Rect2(0, 0, 1, INSETS.y), Rect2(0, INSETS.y, INSETS.x, -1), Rect2(0, -INSETS.w, 1, INSETS.w),
	]:
		var panel := ColorRect.new()
		panel.color = HUD_COLOR
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.anchor_right = 1.0 if r.size.x == 1 else 0.0
		panel.anchor_bottom = 1.0 if r.size.y == -1 or r.position.y < 0 else 0.0
		panel.anchor_top = 1.0 if r.position.y < 0 else 0.0
		panel.offset_top = r.position.y
		panel.offset_right = 0.0 if r.size.x == 1 else r.size.x
		panel.offset_bottom = -INSETS.w if r.size.y == -1 else (0.0 if r.position.y < 0 else r.size.y)
		root.add_child(panel)
