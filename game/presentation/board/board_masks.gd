extends Node

## Soft masks of the board (drop shadows of the road and scenery, the apron
## halo), baked once per track by mask_baker.gd and shared by every layer
## that samples them (ground, asphalt, road paint): a layer calls [method bind]
## once with its ShaderMaterial and receives the textures, the mapping and the
## fade from then on.
##
## [method request] schedules a bake after [member debounce] seconds of quiet
## (0 = next frame). The footprints render in a throw-away SubViewport (two
## frames), the blur runs on a worker thread, then the masks fade in over
## FADE_SECONDS: never a visible pop of the whole ground. A request that keeps
## the current masks (same track edited) shows the old ones until the new
## ones are ready, then swaps them; during a live edit (a drag) the stale
## group is dimmed out instead of floating in the wrong place. The fade has
## two groups: x = road (drop shadow, apron), y = scenery. A request for
## exactly what is shown (same geometry and scenery) bakes nothing.

## A bake finished (masks bound, or none could be made); the fade may still run.
signal baked
## Nothing pending, no bake running, fade complete.
signal settled

const Baker := preload("res://presentation/board/mask_baker.gd")
const FADE_SECONDS := 0.4
const DIM_SECONDS := 0.12
## [method request] dim flags: groups whose shown masks no longer match.
const DIM_ROAD := 1
const DIM_SCENERY := 2

## Seconds a request waits for quiet before baking (the editor sets it so a
## drag that rebuilds the track every few frames bakes once, when it settles).
var debounce: float = 0.0
## Bakes started since creation (diagnostics, tests).
var bakes_started: int = 0

var _model: TrackModel
var _pending := false
var _wait := 0.0
var _busy := false
var _stale := false
var _task := -1
var _textures: Dictionary = {} ## tight / wide / halo -> ImageTexture
var _signature := 0 ## of the shown masks
var _origin := Vector2.ZERO
var _size := Vector2.ONE
var _fade := Vector2.ZERO
var _tween: Tween
var _materials: Array[WeakRef] = []


func _init() -> void:
	name = "Masks"
	set_process(false)


## Schedules a bake of [param model]. [param keep_current]: the old masks stay
## shown until the new ones replace them (same track edited); otherwise they
## are hidden right away and the new ones fade in. [param dim]: DIM_* flags
## of groups to fade out meanwhile (live edits).
func request(model: TrackModel, keep_current: bool, dim: int = 0) -> void:
	if model != null and not _busy and has_masks() and signature(model) == _signature:
		_model = model
		_pending = false
		set_process(false)
		_fade_to(Vector2.ONE, FADE_SECONDS)
		return
	_model = model
	if not keep_current or model == null:
		_stale = _busy
		_clear()
	if model == null:
		_pending = false
		return
	_pending = true
	_wait = debounce
	set_process(is_inside_tree())
	if dim != 0 and has_masks():
		var to := Vector2(0.0 if dim & DIM_ROAD else _fade.x, 0.0 if dim & DIM_SCENERY else _fade.y)
		_fade_to(to, DIM_SECONDS)


## Bake pending or running.
func is_baking() -> bool:
	return _pending or _busy


func is_settled() -> bool:
	return not is_baking() and (_textures.is_empty() or _fade.is_equal_approx(Vector2.ONE))


func has_masks() -> bool:
	return not _textures.is_empty()


## Current mask texture ("tight", "wide" or "halo"), or null.
func texture(key: String) -> Texture2D:
	return _textures.get(key)


## Current fade (x = road group, y = scenery group).
func fade() -> Vector2:
	return _fade


## Feeds [param mat] the masks now and after every bake / fade step.
func bind(mat: ShaderMaterial) -> void:
	_materials.append(weakref(mat))
	_apply(mat)


## What the masks of [param model] depend on (geometry and scenery, not colours).
static func signature(model: TrackModel) -> int:
	var parts: Array = [model.baked_points()]
	for item in model.decorations:
		parts.append([item.type, item.position, item.rng_seed, item.rotation, item.scale, item.size])
	return hash(parts)


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE:
		set_process(_pending)
	elif what == NOTIFICATION_PREDELETE and _task >= 0:
		# Freed mid-blur: join the worker (it only touches Images).
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _process(delta: float) -> void:
	if not _pending or _busy:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_pending = false
	_bake(_model)


func _bake(model: TrackModel) -> void:
	bakes_started += 1
	if DisplayServer.get_name() == "headless":
		# No renderer (tests, tools): nothing to read back, keep the plain field.
		set_process(_pending)
		baked.emit()
		return
	_busy = true
	_stale = false
	var rect := Baker.world_rect(model)
	var sig := signature(model)
	var vp := Baker.make_viewport(model, rect)
	add_child(vp)
	vp.canvas_transform = Baker.canvas_transform(rect)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		# Detached meanwhile: the viewport never rendered. Bake on return.
		vp.free()
		_abandon()
		return
	var raw := vp.get_texture().get_image()
	vp.queue_free()
	var result: Dictionary = {}
	if raw != null and not raw.is_empty():
		await _blur(raw, Baker.texel_scale(rect), result)
	if not is_inside_tree():
		_abandon()
		return
	_busy = false
	_install(result, rect, sig)


## Blurs on a worker thread. Needs no tree (the board may be detached
## meanwhile) and owns its task id.
func _blur(raw: Image, k: float, result: Dictionary) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	var task := WorkerThreadPool.add_task(func() -> void: result.merge(Baker.blur_all(raw, k)))
	_task = task
	while not WorkerThreadPool.is_task_completed(task):
		await loop.process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	if _task == task:
		_task = -1


## Left the tree mid-bake: the bake runs again when the board comes back.
func _abandon() -> void:
	_busy = false
	_stale = false
	_pending = _model != null
	_wait = 0.0
	set_process(false)


## Shows a finished bake ({tight, wide, halo} Images over world [param rect])
## unless a newer request made it stale, then fades it in.
func _install(result: Dictionary, rect: Rect2, sig: int) -> void:
	if not _pending:
		set_process(false)
	if _stale or result.is_empty():
		_stale = false
		baked.emit()
		_check_settled()
		return
	_textures.clear()
	for key: String in result:
		_textures[key] = ImageTexture.create_from_image(result[key])
	_origin = rect.position
	_size = rect.size
	_signature = sig
	_apply_all()
	baked.emit()
	_fade_to(Vector2.ONE, FADE_SECONDS)


func _clear() -> void:
	_textures.clear()
	_signature = 0
	_fade_to(Vector2.ZERO, 0.0)


## Tweens the fade to [param target] (duration shrinks with the distance).
func _fade_to(target: Vector2, seconds: float) -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	var dist := maxf(absf(target.x - _fade.x), absf(target.y - _fade.y))
	if seconds <= 0.0 or dist <= 0.0 or not is_inside_tree():
		_set_fade(target)
		_check_settled()
		return
	_tween = create_tween()
	_tween.tween_method(_set_fade, _fade, target, seconds * dist)
	_tween.finished.connect(_check_settled)


func _set_fade(value: Vector2) -> void:
	_fade = value
	_apply_all()


func _check_settled() -> void:
	if is_settled():
		settled.emit()


func _apply_all() -> void:
	var live: Array[WeakRef] = []
	for ref in _materials:
		var mat := ref.get_ref() as ShaderMaterial
		if mat != null:
			_apply(mat)
			live.append(ref)
	_materials = live


func _apply(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter(&"mask_tight_tex", _textures.get("tight"))
	mat.set_shader_parameter(&"mask_wide_tex", _textures.get("wide"))
	mat.set_shader_parameter(&"halo_tex", _textures.get("halo"))
	mat.set_shader_parameter(&"mask_origin", _origin)
	mat.set_shader_parameter(&"mask_size", _size)
	mat.set_shader_parameter(&"mask_fade", _fade if not _textures.is_empty() else Vector2.ZERO)
