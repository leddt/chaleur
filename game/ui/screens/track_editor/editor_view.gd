extends Node
## Keeps the board in step with the document: rebuilds the TrackModel after
## geometry edits (throttled while dragging, a live centerline fills the gap),
## repaints only the layers a colour / scenery edit touched, places the
## preview cars and re-validates the track shortly after each change.

## The model was rebuilt (inspectors show space / corner counts).
signal model_rebuilt
## New validation result ([{key, severity, detail}], TrackValidator format).
signal issues_changed(issues: Array[Dictionary])

const SpaceEdit := preload("res://ui/screens/track_editor/space_edit.gd")

## Seconds between two model rebuilds during a drag.
const DRAG_REBUILD_S := 0.12
## Validation runs this long after the last edit.
const VALIDATE_DELAY_S := 0.3
## Colour edits repaint every board layer: at most once per this delay
## (a colour picker drag sends a change per frame).
const STYLE_REPAINT_S := 0.08
const PREVIEW_CARS := 6

var ed: TrackEditorDoc
var st: TrackEditorState
var board: EditorBoard
var overlay: Node2D
var issues: Array[Dictionary] = []

var _geometry := false
var _layers: Dictionary = {}
var _since := 0.0
var _validate_in := -1.0
var _cars_key := ""
var _style_wait := 0.0


func setup(p_ed: TrackEditorDoc, p_st: TrackEditorState, p_board: EditorBoard, p_overlay: Node2D) -> void:
	ed = p_ed
	st = p_st
	board = p_board
	overlay = p_overlay
	st.selection_changed.connect(_on_selection)
	_geometry = true
	flush()
	validate()


## Document edit listener (TrackEditorDoc.changed).
func on_changed(kind: StringName) -> void:
	match kind:
		TrackEditorDoc.DECOR:
			_layers[EditorBoard.DECOR] = true
		TrackEditorDoc.STYLE:
			_layers[EditorBoard.STYLE] = true
		TrackEditorDoc.META:
			pass
		_:
			_geometry = true
	if kind != TrackEditorDoc.STYLE:
		_validate_in = VALIDATE_DELAY_S
	# Applied in _process: at most one rebuild per frame (sliders, typing),
	# every DRAG_REBUILD_S during a drag (the live centerline fills the gap).
	if ed.in_gesture() and _geometry and st.mode == TrackEditorState.Mode.TRACE:
		st.live_baked = TrackSegmenter.unique_loop(ed.doc.spline.baked_points(TrackGeometry.DRAW_BAKE_INTERVAL))
	overlay.queue_redraw()


## Applies every pending change to the board now.
func flush() -> void:
	_since = 0.0
	var live := ed.in_gesture()
	if _geometry:
		_geometry = false
		_layers.clear()
		var model := TrackModel.from_document(ed.doc, ed.track_id if ed.track_id != "" else "editor")
		if model != null:
			st.model = model
			board.show_track(model, live)
			_cars_key = ""
			st.live_baked = PackedVector2Array()
		else:
			st.live_baked = TrackSegmenter.unique_loop(ed.doc.spline.baked_points(TrackGeometry.DRAW_BAKE_INTERVAL))
		st.clamp_to(ed)
		sync_cars()
		model_rebuilt.emit()
	elif st.model != null:
		# Independent: a scenery edit landing in the colour throttle still lands.
		if _layers.has(EditorBoard.DECOR):
			st.model.decorations = ed.doc.decorations
			board.refresh_layers(EditorBoard.DECOR, live)
		if _layers.has(EditorBoard.STYLE):
			st.model.ground_theme = ed.doc.ground_theme
			st.model.style = ed.doc.style
			board.refresh_layers(EditorBoard.STYLE)
			_style_wait = STYLE_REPAINT_S
		_layers.clear()
		st.clamp_to(ed)
	overlay.queue_redraw()


## Preview cars: two on the selected space / sector, else the starting grid.
func sync_cars() -> void:
	var model := st.model
	if model == null:
		return
	var n := model.space_count()
	var focus := -1
	if st.mode == TrackEditorState.Mode.SPACES and st.space >= 0:
		focus = st.space
	elif st.mode == TrackEditorState.Mode.SECTORS and st.sector >= 0:
		var list := SpaceEdit.sectors(ed.doc, n)
		if st.sector < list.size():
			@warning_ignore("integer_division")
			focus = posmod(int(list[st.sector]["from"]) + SpaceEdit.sector_length(list[st.sector], n) / 2, n)
	var key := "%d/%s/%d" % [focus, st.show_cars, model.get_instance_id()]
	if key == _cars_key:
		return
	_cars_key = key
	var places: Array = []
	for p in PREVIEW_CARS:
		board.add_car(p, Palette.player_color(p), p + 1)
		var shown := st.show_cars and (focus < 0 or p < 2)
		board.set_car_visible(p, shown)
		if focus >= 0:
			places.append({"p": p, "progress": model.geom_to_play(focus), "spot": mini(p, 1)})
		else:
			@warning_ignore("integer_division")
			places.append({"p": p, "progress": -1 - p / TrackGeometry.GRID_PER_SPACE, "spot": p % TrackGeometry.GRID_PER_SPACE})
	board.place_cars(places)


func _process(delta: float) -> void:
	if ed == null:
		return
	_style_wait -= delta
	if _geometry or not _layers.is_empty():
		_since += delta
		var style_only := not _geometry and _layers.size() == 1 and _layers.has(EditorBoard.STYLE)
		if style_only and _style_wait > 0.0:
			pass   # throttled colour repaint (the last colour lands within STYLE_REPAINT_S)
		elif not ed.in_gesture() or _since >= DRAG_REBUILD_S:
			flush()
	if _validate_in >= 0.0:
		_validate_in -= delta
		if _validate_in < 0.0 and not ed.in_gesture():
			validate()
		elif _validate_in < 0.0:
			_validate_in = VALIDATE_DELAY_S


## Checks the document now (also flushes pending geometry).
func validate() -> void:
	_validate_in = -1.0
	if _geometry:
		flush()
	var out: Array[Dictionary] = []
	var clean := ed.doc.name.strip_edges()
	var name_key := TrackLibrary.name_error(clean, ed.track_id)
	if name_key != "":
		out.append(TrackValidator.issue(name_key, TrackValidator.ERROR, {"max": TrackLibrary.MAX_NAME_LENGTH}))
	var model := TrackModel.from_document(ed.doc, "check") if st.live_baked.size() > 0 else st.model
	out.append_array(TrackValidator.check_model(model, ed.doc))
	issues = out
	issues_changed.emit(issues)


func _on_selection() -> void:
	sync_cars()
	overlay.queue_redraw()
