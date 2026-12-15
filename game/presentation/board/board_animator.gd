extends RefCounted

## Car animations for BoardView (moves, bumps, spin-outs, finish). Every
## public method is a coroutine that returns when the animation is over.

const Fx := preload("res://presentation/board/board_fx.gd")

const SECONDS_PER_SPACE := 0.17
const MIN_MOVE_SECONDS := 0.35
## How much each space's own ease shows through the overall ease (0..1).
const PER_SPACE_EASE := 0.45
const BUMP_SECONDS := 0.5
const BUMP_DISTANCE := 7.0
const SPIN_SECONDS := 1.5
const SPIN_TURNS := 2.0
const REAR_WHEELS: Array[Vector2] = [Vector2(-10.0, -5.4), Vector2(-10.0, 5.4)]

var host: Node
var model: TrackModel
var skids: Node2D
var fx_layer: Node2D
## Multiplies every duration; <= 0 means instant.
var time_scale: float = 1.0
## Called as space_entered.call(player, progress) when a moving car reaches a space.
var space_entered: Callable
var _running: Array[Tween] = []


func _init(p_host: Node) -> void:
	host = p_host


## Places a car instantly.
func place(token: CarToken, progress: float, spot: float) -> void:
	token.progress = progress
	token.spot = spot
	token.spin = 0.0
	token.set_pose(model.pose(progress, spot))


## Drives along `path` (progress values), one space after another.
func move(token: CarToken, path: Array[int], spots: Array[int], duration_scale: float, draft: bool) -> void:
	if path.is_empty():
		return
	var nodes: Array[Vector2] = [Vector2(token.progress, token.spot)]
	for i in path.size():
		nodes.append(Vector2(float(path[i]), _spot_for(i, path.size(), spots, token.spot)))
	if time_scale <= 0.0:
		place(token, nodes[-1].x, nodes[-1].y)
		return
	var duration := maxf(MIN_MOVE_SECONDS, SECONDS_PER_SPACE * path.size()) * duration_scale * time_scale
	token.moving = true
	token.set_draft(1.0 if draft else 0.0)
	var reached := [0]
	await _run(duration, func(t: float) -> void:
		var s := _shaped(t) * float(nodes.size() - 1)
		var i := mini(int(s), nodes.size() - 2)
		var u := lerpf(s - float(i), smoothstep(0.0, 1.0, s - float(i)), PER_SPACE_EASE)
		var at := nodes[i].lerp(nodes[i + 1], u)
		place(token, at.x, at.y)
		while reached[0] < i + int(u >= 0.5):
			reached[0] += 1
			if space_entered.is_valid():
				space_entered.call(token.player, path[reached[0] - 1]))
	place(token, nodes[-1].x, nodes[-1].y)
	token.moving = false
	token.set_draft(0.0)


## Blocked: lunge forward, spark, spring back.
func bump(token: CarToken) -> void:
	if time_scale <= 0.0:
		return
	var base := model.pose(token.progress, token.spot)
	var fwd := base.x.normalized()
	var sparked := [false]
	await _run(BUMP_SECONDS * time_scale, func(t: float) -> void:
		var d := 0.0
		if t < 0.3:
			d = BUMP_DISTANCE * ease(t / 0.3, 0.4)
		else:
			var k := (t - 0.3) / 0.7
			d = BUMP_DISTANCE * cos(k * PI * 2.5) * (1.0 - k) * (1.0 - k)
			if not sparked[0]:
				sparked[0] = true
				Fx.sparks(fx_layer, token.local_to_world(Vector2(17.0, 0.0)), -fwd)
		token.set_pose(Transform2D(base.get_rotation(), base.origin + fwd * d)))
	token.set_pose(base)


## Spins twice while sliding back to `back_progress`, leaving skid marks and smoke.
func spin_out(token: CarToken, back_progress: float, back_spot: float) -> void:
	if time_scale <= 0.0:
		place(token, back_progress, back_spot)
		return
	var from := Vector2(token.progress, token.spot)
	var to := Vector2(back_progress, back_spot)
	var smoke := Fx.smoke()
	token.add_child(smoke)
	smoke.emitting = true
	var strokes: Array[int] = []
	for _w in REAR_WHEELS:
		strokes.append(skids.begin_stroke())
	await _run(SPIN_SECONDS * time_scale, func(t: float) -> void:
		var slide := ease(t, 0.35)
		var at := from.lerp(to, slide)
		token.progress = at.x
		token.spot = at.y
		token.spin = TAU * SPIN_TURNS * ease(t, 0.4)
		token.set_pose(model.pose(at.x, at.y))
		if t < 0.85:
			for k in REAR_WHEELS.size():
				skids.add_point(strokes[k], token.local_to_world(REAR_WHEELS[k])))
	place(token, back_progress, back_spot)
	smoke.emitting = false
	if host.is_inside_tree():
		host.get_tree().create_timer(smoke.lifetime + 0.1).timeout.connect(smoke.queue_free)
	else:
		smoke.queue_free()


## Confetti burst over the car.
func celebrate(token: CarToken) -> void:
	Fx.confetti(fx_layer, token.position)
	if time_scale > 0.0 and host.is_inside_tree():
		await host.get_tree().create_timer(1.0 * time_scale).timeout


## Overall ease of a multi-space move: gentle start and stop.
static func _shaped(t: float) -> float:
	return 0.5 - 0.5 * cos(PI * clampf(t, 0.0, 1.0))


static func _spot_for(i: int, count: int, spots: Array[int], current: float) -> float:
	if spots.size() == count:
		return float(spots[i])
	if not spots.is_empty() and i == count - 1:
		return float(spots[spots.size() - 1])
	return current


## Shows or hides [param token], fading over [param seconds] (0 = at once).
func show_token(token: CarToken, shown: bool, seconds: float) -> void:
	if seconds <= 0.0:
		token.visible = shown
		return
	token.visible = true
	token.modulate.a = 0.0 if shown else 1.0
	await fade(token, 1.0 if shown else 0.0, seconds)
	if is_instance_valid(token):
		token.visible = shown
		token.modulate.a = 1.0


## Fades [param token] to [param alpha].
func fade(token: CarToken, alpha: float, seconds: float) -> void:
	var from := token.modulate.a
	await _run(seconds, func(t: float) -> void: token.modulate.a = lerpf(from, alpha, t))


## Ends every running animation at once (the board leaves the tree): the
## awaiting coroutines finish instead of staying suspended forever (a killed
## tween never emits `finished`, which would keep the track model alive).
func finish_all() -> void:
	for tw in _running.duplicate():
		if tw.is_valid() and tw.is_running():
			tw.custom_step(1.0e6)
	_running.clear()


func _run(duration: float, step: Callable) -> void:
	if not host.is_inside_tree():
		step.call(1.0)
		return
	var tw := host.create_tween()
	tw.tween_method(step, 0.0, 1.0, duration)
	_running.append(tw)
	await tw.finished
	_running.erase(tw)
