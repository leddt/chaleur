extends "res://trailer/trailer_shot.gd"
## S17 (bars 33-34, 8 beats): four 2-beat plates with whip-pans between them:
## Limoilou (dirt), Orsainville (grass), « Piste d'essai » (the player track of
## scenario user_track: Orsainville on snow), then the « Circuits » manager
## with player tracks. Plates 1-3 are real BoardViews (cars driving, slow
## sideways drift); the manager is the real screen (pre-loaded under them).
## Cuts on b3 / b5 / b7 = t 1.833 / 2.667 / 3.5. 1 s handles: plate 1 runs
## from t = 0, plate 4 until t = 5.333; the action is t = 1.0 .. 4.333.

const Fx := preload("res://trailer/features/features_fx.gd")
const HANDLE := 1.0
const WHIP := 0.2
## Per plate: track, car spots [progress, spot], camera: offset from the cars'
## centroid (world units), zoom_k, drift (world units / s).
const PLATES := [
	["limoilou", [[30, 0], [29, 1], [27, 0], [26, 1], [24, 0]], Vector2(0, -60), 1.7, Vector2(36, 0)],
	["orsainville", [[12, 0], [11, 1], [10, 0], [8, 1], [7, 0], [5, 1]], Vector2(0, -20), 1.6, Vector2(-36, 0)],
	["", [[19, 1], [18, 0], [16, 1], [15, 0]], Vector2(0, -30), 2.1, Vector2(40, 0)],
]

var _layer: CanvasLayer
var _boards: Array[BoardView] = []
var _whip: ColorRect


func _init() -> void:
	duration = HANDLE + 8 * 60.0 / 144.0 + HANDLE
	bpm = 144.0


func setup() -> void:
	var snow := Catalog.user_track_doc()
	var ids := [TrackLibrary.save_user(snow, Catalog.USER_TRACK_NAME)]
	ids.append(TrackLibrary.save_user(_themed("limoilou", TrackGround.SAND), "Côte-Nord"))
	ids.append(TrackLibrary.save_user(_themed("orsainville", TrackGround.ROCK), "Vieux-Québec"))
	TrackLibrary.clear_cache()
	await go(&"tracks", {"track_id": ids[0]})
	_layer = CanvasLayer.new()
	_layer.layer = 50
	add_child(_layer)
	for i in PLATES.size():
		var root := Control.new()
		root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layer.add_child(root)
		var p: Array = PLATES[i]
		var b := Fx.board(root, str(p[0]) if str(p[0]) != "" else Catalog.USER_TRACK_ID, p[1],
				snow if str(p[0]) == "" else {})
		_boards.append(b)
	_whip = Fx.whip_veil(overlay())
	await wait(0.3)


func timeline() -> void:
	var cuts := [0.0, HANDLE + beat_seconds(2), HANDLE + beat_seconds(4), HANDLE + beat_seconds(6)]
	for i in 3:
		await at(cuts[i])
		_show(i)
		await at(cuts[i + 1] - WHIP * 0.5)
		Fx.whip(_whip, WHIP, 0.08)
		cam().drift(PLATES[i][4] * 12.0, 0.0)
	await at(cuts[3])
	_layer.visible = false
	cam_drift(Vector2.ZERO)
	Fx.ui_push(screen() as Control, 1.1, 1.04, duration - now(), Vector2(0.5, 0.45))


## Shows plate [param i]: its board only, camera on its framing, cars driving.
func _show(i: int) -> void:
	for k in _boards.size():
		_boards[k].get_parent().visible = k == i
	var p: Array = PLATES[i]
	cam().locked = false
	cam_lock(true)
	var pts: Array = []
	for k in (p[1] as Array).size():
		pts.append(car_point(k))
	var c := rect_around(pts).get_center() + (p[2] as Vector2)
	var drift: Vector2 = p[4]
	cam_to(c - drift * 3.0, float(p[3]), 0.0)
	cam_drift(drift)
	var cars: Array = p[1]
	for k in cars.size():
		var start := int(cars[k][0])
		var path: Array[int] = []
		for s in range(1, 4 + (k % 3)):
			path.append(start + s)
		_boards[i].move_car(k, path, [], 1.0)


## The visible plate board (the manager's previews are not ours).
func board() -> BoardView:
	for b in _boards:
		if b.is_visible_in_tree():
			return b
	return super.board()


## A built-in track document on another ground theme.
func _themed(track_id: String, ground: String) -> Dictionary:
	var doc := TrackLibrary.read_document(track_id).duplicate(true)
	doc["ground_theme"] = ground
	return doc
