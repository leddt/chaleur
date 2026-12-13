extends RefCounted
## Flying card helpers for the race director: a temporary [CardView] travels
## between two screen points on an overlay (engine → discard, hand → strip…).
## Durations go through Look.motion (animation-speed setting); with instant
## animations nothing is drawn and the calls return at once.
##
## [codeblock]
## await CardFly.fly(fx_layer, heat_card, engine_pos, discard_pos)
## await CardFly.fly_many(fx_layer, cards, from, to, {"stagger": 0.08, "flip": true})
## [/codeblock]

const BASE_SECONDS := 0.42
const STAGGER := 0.09


## One card from [param from] to [param to] (global coords, card centres).
## opts: seconds, size (CardView.Size), face_up, flip (turn over mid-flight),
## fade (fade out on arrival), scale_to, arc (px of upward arc), delay.
static func fly(layer: Control, card: Dictionary, from: Vector2, to: Vector2, opts: Dictionary = {}) -> void:
	var seconds := _motion(layer, float(opts.get("seconds", BASE_SECONDS)))
	if seconds <= 0.0 or not layer.is_inside_tree():
		return
	var delay := _motion(layer, float(opts.get("delay", 0.0)))
	var size_id: CardView.Size = opts.get("size", CardView.Size.S)
	var view := CardView.make(card, size_id, bool(opts.get("face_up", true)))
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.hover_lift = false
	view.pivot_offset = view.size * 0.5
	layer.add_child(view)
	view.global_position = from - view.size * 0.5
	view.scale = Vector2.ONE * float(opts.get("scale_from", 1.0))
	if delay > 0.0:
		view.modulate.a = 0.0
		await layer.get_tree().create_timer(delay).timeout
		if not is_instance_valid(view):
			return
		view.modulate.a = 1.0
	var start := from - view.size * 0.5
	var end := to - view.size * 0.5
	var arc := float(opts.get("arc", 40.0))
	var tw := view.create_tween().set_parallel()
	tw.tween_method(func(t: float) -> void:
		var e := ease(t, -2.0)
		view.global_position = start.lerp(end, e) + Vector2(0, -arc * sin(PI * e)), 0.0, 1.0, seconds)
	tw.tween_property(view, ^"scale", Vector2.ONE * float(opts.get("scale_to", 0.85)), seconds)
	tw.tween_property(view, ^"rotation", deg_to_rad(float(opts.get("spin", 8.0))), seconds)
	if bool(opts.get("flip", false)):
		view.flip.call_deferred()
	if bool(opts.get("fade", true)):
		tw.tween_property(view, ^"modulate:a", 0.0, seconds * 0.35).set_delay(seconds * 0.7)
	await tw.finished
	if is_instance_valid(view):
		view.queue_free()


## Several cards with a stagger; returns when the last one lands.
static func fly_many(layer: Control, cards: Array, from: Vector2, to: Vector2, opts: Dictionary = {}) -> void:
	if cards.is_empty():
		return
	var stagger := float(opts.get("stagger", STAGGER))
	var last := cards.size() - 1
	for i in cards.size():
		var o := opts.duplicate()
		o["delay"] = float(opts.get("delay", 0.0)) + stagger * i
		if i < last:
			fly(layer, cards[i], from, to, o)
		else:
			await fly(layer, cards[i], from, to, o)


## A plain face-down card dict (unknown card, e.g. another player's draw).
static func back_card() -> Dictionary:
	return {"id": "", "def": "", "kind": "speed", "speed": -1, "speeds": [], "symbols": [], "title": ""}


## A Heat card dict (for Heat moving between engine and discard).
static func heat_card() -> Dictionary:
	return {"id": "", "def": "heat", "kind": "heat", "speed": -1, "speeds": [], "symbols": [], "title": "heat"}


static func _motion(node: Node, seconds: float) -> float:
	var look := node.get_node_or_null(^"/root/Look") if node.is_inside_tree() else null
	return float(look.call(&"motion", seconds)) if look != null else seconds
