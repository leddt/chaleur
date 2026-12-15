extends Control

## Board look comparison: reproducible screenshots and frame-time measurements
## with the framings of the board-look prototypes (docs/shots/proto/, the
## final look in docs/shots/look/). Debug tool, not player-facing.
##   tools/godot.sh res://presentation/board/board_demo_look.tscn -- --out=/abs/dir
##   tools/godot.sh res://presentation/board/board_demo_look.tscn -- --perf
## Shot 6 (race screen with HUD): board_demo_race.tscn.
## Framing (1280x720 stage, BoardView full screen, insets 0, cars = six on the grid):
##   1/2  fit_all on Limoilou / Orsainville.
##   3    Orsainville: rect around the six grid cars + nearest corner badge, grown 70, zoom to fit (max 3).
##   4    Orsainville: zoom 2.0 centred on the decoration whose 640x360 window holds the most kinds/items.
##   5    Orsainville: zoom 1.5 centred on the road point nearest to the shot-4 centre, 5 ground
##        themes, centre 410x330 crop of each.
## With --keep, existing files are skipped; writes go to a temp name then rename.

const Framing := preload("res://presentation/board/board_demo_framing.gd")

const STAGE_SIZE := Vector2i(1280, 720)
const CELL := Vector2i(410, 330)

var _board: BoardView
var _stage: SubViewport
var _root: Control
var _out := ""
var _perf := false
var _keep := false
var _extremes := false ## Extra zoom-limit shots (MAX_ZOOM, 0.6 x fit) for AA checks.
var _frame_times: PackedFloat32Array = PackedFloat32Array()
var _last_usec := 0
var _recording := false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg == "--perf":
			_perf = true
		elif arg == "--keep":
			_keep = true
		elif arg == "--extremes":
			_extremes = true
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	var container := SubViewportContainer.new()
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(container)
	_stage = SubViewport.new()
	_stage.size = STAGE_SIZE
	container.add_child(_stage)
	_root = Control.new()
	_root.size = Vector2(STAGE_SIZE)
	_stage.add_child(_root)
	_board = BoardView.new()
	_board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_board)
	_board.time_scale = 0.0
	await _frames(2)
	if _perf:
		await _run_perf()
	else:
		await _run_shots()
	get_tree().quit()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _recording and _last_usec > 0:
		_frame_times.append(float(now - _last_usec) / 1000.0)
	_last_usec = now


# --- Shots -------------------------------------------------------------------

func _run_shots() -> void:
	var limoilou := TrackLibrary.load("limoilou")
	var ors := TrackLibrary.load("orsainville")
	_board.set_track(limoilou)
	await _board.fit_all()
	await _shot("1_limoilou_fit.png")
	_board.set_track(ors)
	await _board.fit_all()
	await _shot("2_orsainville_fit.png")
	_place_grid(ors)
	var grid := Framing.grid_rect(_board, ors)
	_frame(grid.get_center(), minf(minf(1280.0 / grid.size.x, 720.0 / grid.size.y), 3.0))
	await _shot("3_grid_close.png")
	_board.clear_cars()
	var decor_c := Framing.decor_centre(ors, Vector2(640, 360))
	_frame(decor_c, 2.0)
	await _shot("4_decor_close.png")
	await _themes(ors, Framing.nearest_road_point(ors, decor_c))
	if _extremes:
		_frame(decor_c + Vector2(-40, 10), BoardCamera.MAX_ZOOM)
		await _shot("x_max_zoom_decor.png")
		_place_grid(ors)
		_frame(_board.car_position(0) + Vector2(-20, 0), BoardCamera.MAX_ZOOM)
		await _shot("x_max_zoom_grid.png")
		await _board.fit_all()
		_frame(_board.view_center(), _board.zoom() * BoardCamera.MIN_ZOOM_FACTOR)
		await _shot("x_min_zoom.png")


func _place_grid(model: TrackModel) -> void:
	var rt := model.to_race_track(2)
	var grid: Dictionary = {}
	for i in 6:
		_board.add_car(i, CarColors.color(i), i + 1)
		grid[i] = rt.grid_position(i)
	_board.place_cars(grid)


func _frame(centre: Vector2, zoom: float) -> void:
	_board.snap_view(centre, zoom)


func _themes(model: TrackModel, centre: Vector2) -> void:
	var saved := model.ground_theme
	var images: Array[Image] = []
	for theme in TrackGround.THEMES:
		model.ground_theme = theme
		_board.set_track(model)
		_frame(centre, 1.5)
		await _masks()
		await _frames(3)
		await RenderingServer.frame_post_draw
		var img := _stage.get_texture().get_image()
		var origin := (STAGE_SIZE - CELL) / 2
		images.append(img.get_region(Rect2i(origin, CELL)))
	model.ground_theme = saved
	_board.set_track(model)
	var sheet := Framing.theme_sheet(images, STAGE_SIZE, CELL)
	_root.add_child(sheet)
	await _shot("5_themes.png")
	sheet.queue_free()


func _shot(file_name: String) -> void:
	await _masks()
	await _frames(3)
	await RenderingServer.frame_post_draw
	if _out == "":
		return
	var final := "%s/%s" % [_out, file_name]
	if _keep and FileAccess.file_exists(final):
		print("skip existing ", final)
		return
	var tmp := "%s/.tmp_%d_%s" % [_out, OS.get_process_id(), file_name]
	_stage.get_texture().get_image().save_png(tmp)
	if _keep and FileAccess.file_exists(final):
		DirAccess.remove_absolute(tmp)
		return
	DirAccess.rename_absolute(tmp, final)
	print("shot ", final)


## The soft masks bake a few frames after set_track, then fade in.
func _masks() -> void:
	await _board.masks_settled()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


# --- Perf --------------------------------------------------------------------

func _run_perf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var ors := TrackLibrary.load("orsainville")
	_board.set_track(ors)
	_place_grid(ors)
	await _board.fit_all()
	await _masks()
	var fit := _board.zoom()
	var fit_c := _board.view_center()
	var results := {}
	for zoom_name: String in ["fit", "close"]:
		var z := fit if zoom_name == "fit" else 2.0
		_frame(fit_c, z)
		await _frames(60)
		results["still_" + zoom_name] = await _measure(300, func(_k: int) -> void: pass)
		results["pan_" + zoom_name] = await _measure(300, func(k: int) -> void:
			var t := float(k) / 300.0 * TAU
			_frame(fit_c + Vector2(cos(t), sin(2.0 * t) * 0.5) * 400.0, z))
	print("PERF look=final %s" % JSON.stringify(results))


func _measure(frames: int, step: Callable) -> Dictionary:
	_frame_times.clear()
	_last_usec = 0
	_recording = true
	for k in frames:
		step.call(k)
		await get_tree().process_frame
	_recording = false
	var sorted := _frame_times.duplicate()
	sorted.sort()
	var total := 0.0
	for t in _frame_times:
		total += t
	return {
		"avg_ms": snappedf(total / maxf(_frame_times.size(), 1.0), 0.01),
		"p95_ms": snappedf(sorted[int(sorted.size() * 0.95)] if sorted.size() > 0 else 0.0, 0.01),
	}
