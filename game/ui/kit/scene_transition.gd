class_name SceneTransition
extends CanvasLayer
## Full-screen fade used by the Router between screens.
##
## [codeblock]
## await SceneTransition.cover(get_tree())     # fade to black (input blocked)
## get_tree().change_scene_to_packed(scene)
## await SceneTransition.reveal(get_tree())    # fade back in
## [/codeblock]

const NODE_NAME := &"SceneTransition"
const DEFAULT_SECONDS := 0.22

var _veil: ColorRect
var _tween: Tween


## Fades the veil in over the whole window; input is blocked while covered.
static func cover(tree: SceneTree, seconds: float = DEFAULT_SECONDS) -> void:
	var t := _instance(tree)
	t._veil.mouse_filter = Control.MOUSE_FILTER_STOP
	await t._fade(1.0, seconds)


## Fades the veil out and releases input.
static func reveal(tree: SceneTree, seconds: float = DEFAULT_SECONDS) -> void:
	var t := _instance(tree)
	await t._fade(0.0, seconds)
	t._veil.mouse_filter = Control.MOUSE_FILTER_IGNORE


## True while the veil is (partly) visible.
static func is_covering(tree: SceneTree) -> bool:
	var t := tree.root.get_node_or_null(NodePath(NODE_NAME)) as SceneTransition
	return t != null and t._veil.modulate.a > 0.0


static func _instance(tree: SceneTree) -> SceneTransition:
	var t := tree.root.get_node_or_null(NodePath(NODE_NAME)) as SceneTransition
	if t == null:
		t = SceneTransition.new()
		t.name = NODE_NAME
		tree.root.add_child(t)
	return t


func _init() -> void:
	layer = 120
	_veil = ColorRect.new()
	_veil.color = Look.BG
	_veil.modulate.a = 0.0
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_veil)


func _fade(target: float, seconds: float) -> void:
	if _tween != null:
		_tween.kill()
	if seconds <= 0.0:
		_veil.modulate.a = target
		return
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_veil, ^"modulate:a", target, seconds)
	await _tween.finished
