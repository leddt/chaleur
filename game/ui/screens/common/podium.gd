extends Control
## Animated podium for the results screen: blocks 2-1-3 rise one after the
## other, the cars (real car sprites in seat colours) drop onto them, then
## confetti. Places 4+ are listed underneath by the results screen.

signal finished

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const HEIGHTS := {1: 190.0, 2: 140.0, 3: 100.0}
const BLOCK_W := 150.0
const GAP := 14.0
const WINNER_MAX_W := BLOCK_W * 1.5

## [{name, color, rank}] for ranks 1..3 (fewer if fewer cars).
var entries: Array[Dictionary] = []
var _blocks: Dictionary[int, Control] = {}
var _cars: Dictionary[int, Node2D] = {}
var _tags: Dictionary[int, Control] = {}
var _confetti: CPUParticles2D


func _init() -> void:
	custom_minimum_size = Vector2(BLOCK_W * 3 + GAP * 2, 330)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(p_entries: Array[Dictionary]) -> void:
	entries = p_entries
	for e in entries:
		var rank := int(e["rank"])
		if not HEIGHTS.has(rank):
			continue
		var block := _block(rank, e["color"])
		add_child(block)
		_blocks[rank] = block
		var car := CarSprite.new()
		car.body_color = e["color"]
		car.rotation = -PI * 0.5
		car.scale = Vector2.ONE * 2.6
		add_child(car)
		_cars[rank] = car
		var tag: Control = winner_tag(str(e["name"])) if rank == 1 else _tag(str(e["name"]))
		add_child(tag)
		_tags[rank] = tag
	_confetti = _make_confetti()
	add_child(_confetti)
	resized.connect(_layout.bind(1.0))
	_layout(0.0)


## The winner's name burns (reward moment): flames grow once the podium is up.
## Long names shrink to fit about one and a half blocks.
static func winner_tag(winner: String) -> KitFlameText:
	var f := KitFlameText.make(winner, Look.FS_XL, KitFlameText.Style.WINNER)
	while f.font_size > Look.FS_S and f.text_size().x > WINNER_MAX_W:
		f.font_size -= 1
	f.custom_minimum_size = f.text_size()
	return f


func _tag(text: String) -> Label:
	var tag := Ui.label(text, &"Heading", Look.FS_M)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.custom_minimum_size = Vector2(BLOCK_W, 0)
	tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return tag


func winner_flame() -> KitFlameText:
	return _tags.get(1) as KitFlameText


func _column_x(rank: int) -> float:
	var left := (size.x - (BLOCK_W * 3 + GAP * 2)) * 0.5
	var slot: int = {2: 0, 1: 1, 3: 2}[rank]
	return left + slot * (BLOCK_W + GAP)


## Places everything at progress [param t] (0 = blocks flat, 1 = final).
func _layout(t: float) -> void:
	for rank: int in _blocks:
		_place(rank, t)


func _place(rank: int, t: float) -> void:
	var h: float = HEIGHTS[rank] * t
	var x := _column_x(rank)
	var block := _blocks[rank]
	block.position = Vector2(x, size.y - h)
	block.size = Vector2(BLOCK_W, maxf(h, 0.0))
	_cars[rank].position = Vector2(x + BLOCK_W * 0.5, size.y - h - 52.0)
	var tag := _tags[rank]
	if tag is KitFlameText:
		var ts := (tag as KitFlameText).text_size()
		tag.position = Vector2(x + (BLOCK_W - ts.x) * 0.5, size.y - h - 102.0 - ts.y)
		tag.size = ts
	else:
		tag.position = Vector2(x, size.y - h - 128.0)
		tag.size = Vector2(BLOCK_W, 30)


func _place_at(t: float, rank: int) -> void:
	_place(rank, t)


## Plays the reveal (3rd, 2nd, then the winner) and the confetti.
func play() -> void:
	var flame := winner_flame()
	if flame != null:
		flame.douse()
	for rank: int in _blocks:
		_cars[rank].modulate.a = 0.0
		_tags[rank].modulate.a = 0.0
		_place(rank, 0.0)
	for rank: int in [3, 2, 1]:
		if not _blocks.has(rank):
			continue
		var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_method(_place_at.bind(rank), 0.0, 1.0, Look.motion(0.55))
		tw.parallel().tween_property(_cars[rank], ^"modulate:a", 1.0, Look.motion(0.3)).set_delay(Look.motion(0.25))
		tw.parallel().tween_property(_tags[rank], ^"modulate:a", 1.0, Look.motion(0.3)).set_delay(Look.motion(0.35))
		await tw.finished
	if _blocks.has(1):
		_confetti.position = Vector2(_column_x(1) + BLOCK_W * 0.5, size.y - HEIGHTS[1] - 140.0)
		_confetti.emitting = true
	if flame != null:
		flame.ignite(Look.motion(0.9))
	finished.emit()


func _block(rank: int, color: Color) -> Control:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Look.SURFACE_HI.lerp(color, 0.18)
	sb.border_width_top = 6
	sb.border_color = color
	sb.corner_radius_top_left = Look.RADIUS_M
	sb.corner_radius_top_right = Look.RADIUS_M
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 10
	p.add_theme_stylebox_override(&"panel", sb)
	p.clip_contents = true
	var l := Ui.label(str(rank), &"BigNumber", 64 if rank == 1 else 52, Look.MUSTARD if rank == 1 else Look.TEXT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	p.add_child(l)
	return p


func _make_confetti() -> CPUParticles2D:
	var c := CPUParticles2D.new()
	c.emitting = false
	c.one_shot = true
	c.amount = 140
	c.lifetime = 2.6
	c.explosiveness = 0.85
	c.direction = Vector2.UP
	c.spread = 70.0
	c.initial_velocity_min = 220.0
	c.initial_velocity_max = 420.0
	c.gravity = Vector2(0, 380)
	c.angular_velocity_min = -360.0
	c.angular_velocity_max = 360.0
	c.scale_amount_min = 3.0
	c.scale_amount_max = 6.0
	var g := Gradient.new()
	g.colors = PackedColorArray([Look.MUSTARD, Look.RACE_RED, Look.KERB_WHITE, Look.COOLDOWN, Look.SUCCESS])
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	c.color_initial_ramp = g
	return c
