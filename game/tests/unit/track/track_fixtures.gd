extends RefCounted

## Shared builders for track tests (not a test script: no `test_` prefix).


## Closed loop of `count` AUTO_SMOOTH points on a circle (count=3: triangle).
static func regular_spline(center: Vector2, radius: float, count: int = 3) -> TrackSpline:
	return TrackSpline.from_dict({"points": regular_points(center, radius, count)})


static func regular_points(center: Vector2, radius: float, count: int = 3) -> Array:
	var pts: Array = []
	for i in count:
		var angle := -PI * 0.5 + TAU * float(i) / float(count)
		var p := center + Vector2(cos(angle), sin(angle)) * radius
		pts.append({"x": p.x, "y": p.y, "type": TrackSpline.PointType.AUTO_SMOOTH})
	return pts


static func segment_params(algo: TrackSegmenter.Algorithm, car_len: float = 36.0) -> TrackSegmenter.Params:
	var p := TrackSegmenter.Params.new()
	p.algorithm = algo
	p.car_length = car_len
	p.target_space_len = car_len
	return p


## Small valid document (v1 bind test sample).
static func sample_document() -> Dictionary:
	return {
		"version": 1,
		"name": "Bind Test",
		"spline": {"points": regular_points(Vector2(400, 300), 140.0)},
		"segmentation": {"algorithm": 1, "car_length": 40.0, "target_space_len": 40.0},
		"start_space": 3,
		"start_heat": 5,
		"start_stress": 1,
		"corners": [
			{"space": 5, "speed_limit": 4, "outside": true, "offset": [0.0, 0.0]},
			{"space": 10, "speed_limit": 3, "outside": false, "offset": [2.0, -1.0]},
		],
		"kerbs": [
			{"space": 5, "inside": true, "outside": true},
			{"space": 8, "inside": false, "outside": true},
			{"space": 9, "inside": false, "outside": false},
		],
		"sector_flip_race_line": [{"key": 5}],
	}
