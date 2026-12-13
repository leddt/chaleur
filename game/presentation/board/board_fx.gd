extends RefCounted

## Particle effects for the board (CPUParticles2D, world-space emission).
## One-shot effects free themselves when done.

static var _dot: Texture2D


## Soft round particle texture.
static func dot_texture() -> Texture2D:
	if _dot == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 32
		tex.height = 32
		_dot = tex
	return _dot


## Continuous exhaust puffs; toggle `emitting` while the car moves.
static func exhaust() -> CPUParticles2D:
	var p := _base(26, 0.75, dot_texture())
	p.local_coords = false
	p.direction = Vector2(-1, 0)
	p.spread = 14.0
	p.initial_velocity_min = 14.0
	p.initial_velocity_max = 26.0
	p.damping_min = 10.0
	p.damping_max = 20.0
	p.scale_amount_min = 0.16
	p.scale_amount_max = 0.28
	p.scale_amount_curve = _curve(0.6, 1.8)
	p.color_ramp = _ramp(Color(0.8, 0.8, 0.8, 0.6), Color(0.65, 0.65, 0.65, 0.0))
	p.emitting = false
	return p


## Tyre smoke while spinning; toggle `emitting`.
static func smoke() -> CPUParticles2D:
	var p := _base(46, 1.4, dot_texture())
	p.local_coords = false
	p.direction = Vector2(-1, 0)
	p.spread = 180.0
	p.initial_velocity_min = 6.0
	p.initial_velocity_max = 20.0
	p.damping_min = 6.0
	p.damping_max = 12.0
	p.scale_amount_min = 0.35
	p.scale_amount_max = 0.7
	p.scale_amount_curve = _curve(0.5, 2.2)
	p.color_ramp = _ramp(Color(0.86, 0.86, 0.84, 0.55), Color(0.8, 0.8, 0.78, 0.0))
	p.emitting = false
	return p


## Burst of sparks toward `dir`.
static func sparks(parent: Node, pos: Vector2, dir: Vector2) -> void:
	var p := _base(22, 0.45, dot_texture())
	p.one_shot = true
	p.explosiveness = 0.95
	p.position = pos
	p.direction = dir
	p.spread = 55.0
	p.initial_velocity_min = 50.0
	p.initial_velocity_max = 110.0
	p.damping_min = 120.0
	p.damping_max = 200.0
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.1
	p.color_ramp = _ramp(Color(1.0, 0.92, 0.55, 1.0), Color(1.0, 0.55, 0.15, 0.0))
	_fire(parent, p)


## Confetti burst (finish).
static func confetti(parent: Node, pos: Vector2) -> void:
	var p := _base(140, 1.8, null)
	p.one_shot = true
	p.explosiveness = 0.9
	p.position = pos
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 150.0
	p.damping_min = 70.0
	p.damping_max = 110.0
	p.angular_velocity_min = -540.0
	p.angular_velocity_max = 540.0
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.scale_amount_min = 2.6
	p.scale_amount_max = 4.4
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
	g.colors = PackedColorArray([
		Color("f4f1e8"), Color("e64c9c"), Color("2f6fe4"), Color("f2c230"), Color("1e9e57"), Color("f4f1e8"),
	])
	p.color_initial_ramp = g
	p.color_ramp = _ramp(Color.WHITE, Color(1, 1, 1, 0))
	_fire(parent, p)


static func _base(amount: int, lifetime: float, texture: Texture2D) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.texture = texture
	p.gravity = Vector2.ZERO
	return p


static func _fire(parent: Node, p: CPUParticles2D) -> void:
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true


static func _curve(start: float, end: float) -> Curve:
	var c := Curve.new()
	c.max_value = maxf(start, end)
	c.add_point(Vector2(0.0, start))
	c.add_point(Vector2(1.0, end))
	return c


static func _ramp(from: Color, to: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, from)
	g.set_color(1, to)
	return g
