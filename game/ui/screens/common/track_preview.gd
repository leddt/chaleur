extends PanelContainer
## Live preview of a track (setup, lobby, track manager): the real board
## renderer (whole track fitted) with the seats' cars on the starting grid.
## [method set_track] loads a library id; [method set_model] shows any model
## (a lobby client previews the host's player track from Net.lobby_track()).

var board: BoardView
var _track_id := ""
var _model: TrackModel
var _colors: Array[int] = []


func _init() -> void:
	theme_type_variation = &"Inset"
	clip_contents = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = Look.SURFACE_LO
	sb.set_corner_radius_all(Look.RADIUS_M)
	sb.set_border_width_all(1)
	sb.border_color = Look.LINE_SOFT
	add_theme_stylebox_override(&"panel", sb)
	board = BoardView.new()
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(board)


## Shows [param track_id] (no-op if already shown).
func set_track(track_id: String) -> void:
	var model := TrackLibrary.load(track_id) if track_id != "" else null
	if track_id == _track_id and model == _model:
		return
	_track_id = track_id
	set_model(model)


## Shows [param model] (no-op if already shown; null hides the board).
func set_model(model: TrackModel) -> void:
	if model == _model:
		return
	_model = model
	board.visible = model != null
	if model == null:
		board.clear_cars()
		return
	_track_id = model.id
	board.clear_cars()
	board.set_track(model)
	_place()
	board.fit_all.call_deferred()


func current_model() -> TrackModel:
	return _model


## Cars on the grid, one per seat colour index (pole first).
func set_cars(color_indices: Array[int]) -> void:
	if color_indices == _colors:
		return
	_colors = color_indices.duplicate()
	_place()


func _place() -> void:
	var track := board.track()
	if track == null:
		return
	board.clear_cars()
	if _colors.is_empty() or track.space_count() < TrackValidator.MIN_SPACES:
		return
	var rt := track.to_race_track(1)
	var positions: Dictionary = {}
	for i in _colors.size():
		board.add_car(i, Palette.player_color(_colors[i]), i + 1)
		positions[i] = rt.grid_position(i)
	board.place_cars(positions)
