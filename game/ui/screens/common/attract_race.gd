extends Control
## Title-screen background: a real all-bot race on a private Session (never
## the `Session` autoload, never saved), replayed on a BoardView with a slow
## follow camera. Loops forever, alternating tracks.

const SessionScript := preload("res://session/session.gd")
const SaveStore := preload("res://session/save_store.gd")
const CAR_COUNT := 5
const LAPS := 2
## Slower than the race screen: it is scenery.
const MOVE_SCALE := 1.35

## Screen px hidden by the menu column (BoardView insets).
var left_inset := 0.0:
	set(value):
		left_inset = value
		if _board != null:
			_board.set_insets(value, 0, 0, 0)

var _board: BoardView
var _session: SessionScript
var _queue: Array[Dictionary] = []
var _track_index := 0
var _running := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board = BoardView.new()
	_board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_board)
	_board.set_insets(left_inset, 0, 0, 0)
	_session = SessionScript.new()
	_session.autosave = false
	_session.save_store = SaveStore.new("user://attract/unused.json")
	add_child(_session)
	_session.events_published.connect(_on_events)
	_track_index = randi() % maxi(TrackLibrary.list_builtin(true).size(), 1)
	_new_race()
	_loop()


func _exit_tree() -> void:
	_running = false


## The board (tests / screenshots).
func board() -> BoardView:
	return _board


func _new_race() -> void:
	_queue.clear()
	if _session.has_match():
		_session.end_match()
	var tracks := TrackLibrary.list_builtin(true)
	if tracks.is_empty():
		return
	var info: TrackInfo = tracks[_track_index % tracks.size()]
	_track_index += 1
	var seats: Array[SeatInfo] = []
	for i in CAR_COUNT:
		seats.append(SeatInfo.bot(Txt.UI.default_name(i), i, i % 3))
	var config := RaceConfig.make([], LAPS, randi() % 100000)
	if not _session.start_local(config, info.id, seats):
		return
	_board.clear_cars()
	_board.set_track(_session.track_model())
	for i in CAR_COUNT:
		_board.add_car(i, Palette.player_color(i), i + 1)
	var snap := _session.public_snapshot()
	var positions: Dictionary = {}
	for pl: Dictionary in snap.get("players", []):
		positions[int(pl["id"])] = {"progress": int(pl["progress"]), "spot": int(pl["spot"])}
	_board.place_cars(positions)
	_queue.clear()
	_board.follow_car(0)


func _on_events(events: Array[Dictionary]) -> void:
	for ev in events:
		match str(ev.get("type", "")):
			"move", "spin_out", "blocked", "finish_crossed", "race_finished":
				_queue.append(ev)


func _loop() -> void:
	_running = true
	while _running and is_inside_tree():
		if _queue.is_empty():
			if not _session.is_active():
				await get_tree().create_timer(1.5).timeout
				_new_race()
				continue
			if not _session.pump():
				await get_tree().process_frame
			continue
		await _play(_queue.pop_front())


func _play(ev: Dictionary) -> void:
	var p := int(ev.get("p", -1))
	match str(ev["type"]):
		"move":
			if str(ev.get("cause", "")) == "spin_out":
				return
			var path: Array[int] = []
			for v: Variant in ev.get("path", []):
				path.append(int(v))
			if path.is_empty():
				return
			var to: Dictionary = ev.get("to", {})
			_board.follow_car(p)
			var spots: Array[int] = [int(to.get("spot", 0))]
			var effect := BoardView.MoveEffect.SLIPSTREAM if ev.get("cause") == "slipstream" else BoardView.MoveEffect.NORMAL
			await _board.move_car(p, path, spots, MOVE_SCALE, effect)
		"spin_out":
			await _board.spin_out_car(p, ev.get("back_to", {}))
		"blocked":
			await _board.bump_car(p)
		"finish_crossed":
			_board.celebrate_finish(p)
		"race_finished":
			await get_tree().create_timer(2.5).timeout
