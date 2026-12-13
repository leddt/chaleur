extends RefCounted

## Bleachers as flat vector illustration: concrete slab, stepped tiers (seat
## plank + riser), a roof slab over the back tiers with panel seams and a
## kerb-striped fascia, a thin keyline. Spectators sit in tidy rows on the
## uncovered tiers (MultiMesh, crowd.gdshader): few, muted colours over a
## tint strip that is all that remains when they get too small to read.

const DecorBatch := preload("res://presentation/board/decor_batch.gd")
const Ink := preload("res://presentation/board/ink.gd")

const CONCRETE := Color("d2cbbb")
const RISER := Color("a59d8d")
const ROOF := Color("d8d1c2")
const FRAME := Color("3b4049")
## Crowd shirts: a few UI accents, muted toward the concrete.
const SHIRTS: Array[Color] = [Color("c8372a"), Color("eaa519"), Color("1f4e6b"), Color("8a7f6a"), Color("2a2e35")]
const SHIRT_MUTE := 0.25
## Tint strip under each crowd row (the crowd's average tone).
const STRIP := Color("9b8f7f")
const SEAT_SPACING := 4.6
const PERSON_RADIUS := 2.0
const OCCUPANCY := 0.7
const FASCIA_STRIPE := 6.0
## Minimum contrast of the second kerb colour against the roof for stripes.
const FASCIA_MIN_CONTRAST := 1.4


## Layout of one stand in its local frame (x along the width, y across).
class Layout:
	extends RefCounted

	var hx: float
	var hy: float
	var tiers: int
	var roof_tiers: int
	## +1 when the road (front, lowest tier) is on the local +y side.
	var front: float

	## Centre y of tier [param t] (0 = front).
	func tier_y(t: int) -> float:
		return front * (hy - (float(t) + 0.5) * TrackDecor.BLEACHER_TIER_DEPTH)

	func roof_center_y() -> float:
		return -front * (hy - float(roof_tiers) * TrackDecor.BLEACHER_TIER_DEPTH * 0.5 + 0.6)

	func roof_half() -> Vector2:
		return Vector2(hx + 1.2, float(roof_tiers) * TrackDecor.BLEACHER_TIER_DEPTH * 0.5 + 0.6)

	func open_tiers() -> int:
		return tiers - roof_tiers


static func layout(item: TrackDecor.Item, model: TrackModel) -> Layout:
	return layout_with(item, front_sign(item, model))


## Layout with a known road side ([method front_sign]; editor previews use +1).
static func layout_with(item: TrackDecor.Item, front: float) -> Layout:
	var l := Layout.new()
	l.tiers = TrackDecor.bleacher_tier_count(item.size)
	l.hx = item.size.x * 0.5
	l.hy = float(l.tiers) * TrackDecor.BLEACHER_TIER_DEPTH * 0.5
	l.roof_tiers = 0 if l.tiers < 2 else maxi(1, int(round(float(l.tiers) * 0.4)))
	l.front = front
	return l


static func draw(canvas: CanvasItem, item: TrackDecor.Item, style: TrackStyle, front: float) -> void:
	var l := layout_with(item, front)
	var td := TrackDecor.BLEACHER_TIER_DEPTH
	var w := l.hx * 2.0
	var xf := item.xform()
	var slab := Rect2(-l.hx, -l.hy, w, l.hy * 2.0)
	Ink.rect(canvas, xf, slab, CONCRETE.darkened(0.08))
	for t in l.tiers:
		var yc := l.tier_y(t)
		var plank := CONCRETE.lightened(0.05 * float(t) / maxf(float(l.tiers - 1), 1.0))
		Ink.rect(canvas, xf, Rect2(-l.hx + 1.2, yc - td * 0.5 + 0.4, w - 2.4, td - 0.8), plank)
		Ink.rect(canvas, xf, Rect2(-l.hx + 1.2, yc + l.front * (td * 0.5 - 0.9) - 0.6, w - 2.4, 1.2), RISER)
		if t < l.open_tiers():
			Ink.rect(canvas, xf, Rect2(-l.hx + 1.6, yc - l.front * 0.4 - 1.6, w - 3.2, 3.2), STRIP)
	Ink.outline(canvas, Ink.quad(xf, slab), FRAME, 0.9)
	if l.roof_tiers > 0:
		_draw_roof(canvas, xf, l, style)


static func _draw_roof(canvas: CanvasItem, xf: Transform2D, l: Layout, style: TrackStyle) -> void:
	var ry := l.roof_center_y()
	var half := l.roof_half()
	var roof := Rect2(-half.x, ry - half.y, half.x * 2.0, half.y * 2.0)
	Ink.rect(canvas, xf, roof, ROOF)
	var seams := maxi(1, int(l.hx * 2.0 / 14.0))
	var seam_w := half.x * 2.0 / float(seams)
	for k in range(1, seams):
		var x := -half.x + seam_w * float(k)
		Ink.rect(canvas, xf, Rect2(x - 0.3, roof.position.y + 0.8, 0.6, roof.size.y - 1.6), ROOF.darkened(0.1))
	# Fascia along the front edge of the roof: a dark keyline, a solid band in
	# the first kerb colour, the second kerb colour as stripes only when it
	# stands out from the roof (a pale stripe would read as isolated ticks).
	# One stripe period per seam span, so stripes line up with the panels.
	var fy := ry + l.front * (half.y - 0.9) - 0.9
	Ink.rect(canvas, xf, Rect2(-half.x, fy - 0.5, half.x * 2.0, 2.8), FRAME)
	Ink.rect(canvas, xf, Rect2(-half.x, fy, half.x * 2.0, 1.8), style.kerb_a)
	if BoardStyle.contrast(style.kerb_b, ROOF) >= FASCIA_MIN_CONTRAST:
		var periods := maxi(1, roundi(seam_w / (FASCIA_STRIPE * 2.0)))
		var pitch := seam_w / float(periods)
		for i in seams * periods:
			var x0 := -half.x + pitch * (float(i) + 0.5)
			Ink.rect(canvas, xf, Rect2(x0, fy, pitch * 0.5, 1.8), style.kerb_b)
	Ink.outline(canvas, Ink.quad(xf, roof), FRAME, 0.9)


## Tidy rows of spectators on the uncovered tiers.
## custom = (phase, head shade, road side).
static func add_crowd(batch: DecorBatch, item: TrackDecor.Item, front: float) -> void:
	var l := layout_with(item, front)
	var rng := RandomNumberGenerator.new()
	rng.seed = (item.rng_seed if item.rng_seed != 0 else 1) * 7919 + 17
	var seats := maxi(1, int(floor((item.size.x - 3.0) / SEAT_SPACING)))
	var x0 := -(float(seats) - 1.0) * SEAT_SPACING * 0.5
	var xf := item.xform()
	for t in l.open_tiers():
		var y := l.tier_y(t) - l.front * 0.4
		for i in seats:
			if rng.randf() > OCCUPANCY:
				continue
			var local := Vector2(x0 + float(i) * SEAT_SPACING + (0.7 if t % 2 == 1 else 0.0), y)
			if absf(local.x) > l.hx - 2.2:
				continue
			var shirt := SHIRTS[rng.randi() % SHIRTS.size()].lerp(CONCRETE, SHIRT_MUTE)
			batch.add(xf * local, PERSON_RADIUS, shirt, Color(rng.randf() * TAU, rng.randf(), l.front, 0.0), item.rotation)


## +1 if the nearest road point is on the stand's local +y side, else -1.
static func front_sign(item: TrackDecor.Item, model: TrackModel) -> float:
	var best := INF
	var best_p := item.position
	for p in model.baked_points():
		var d := p.distance_squared_to(item.position)
		if d < best:
			best = d
			best_p = p
	var local := item.xform().basis_xform_inv(best_p - item.position)
	return 1.0 if local.y >= 0.0 else -1.0
