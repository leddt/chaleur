extends RefCounted

## Rocks as flat vector illustration: a smoothed (Chaikin) silhouette in three
## flat tones (shade crescent, body, a lit facet cut by a straight chord) and
## an anti-aliased keyline. Tinted toward the ground theme. Drop shadows are
## baked into the ground masks.

const Ink := preload("res://presentation/board/ink.gd")

const LIGHT_DIR := Vector2(-0.55, -0.83)
const ROCK_GREY := Color(0.56, 0.54, 0.51)
## Rocks closer than this in luminance to the ground are darkened until they
## are this much darker (a rock on the rock theme must read as an object).
const MIN_LUMA_GAP := 0.12


## Base rock colour for a ground theme.
static func base_color(ground_theme: String) -> Color:
	var g := TrackGround.preset(ground_theme)
	var c := ROCK_GREY.lerp(g.vein.lerp(g.base, 0.5), 0.28)
	var cl := c.get_luminance()
	var gl := g.base.get_luminance()
	if absf(cl - gl) < MIN_LUMA_GAP:
		c = c.darkened(clampf(1.0 - (gl - MIN_LUMA_GAP) / maxf(cl, 0.001), 0.0, 0.6))
	return c


static func draw(canvas: CanvasItem, item: TrackDecor.Item, rock_base: Color) -> void:
	var shape := TrackDecor.rock_shape(item)
	var xf := item.xform()
	var local := PackedVector2Array()
	for i in shape.radii.size():
		var ang := shape.rotation + TAU * float(i) / float(shape.radii.size())
		local.append(Vector2(cos(ang), sin(ang)) * shape.radii[i])
	local = _chaikin(_chaikin(local, 0.18), 0.22)
	var outer := xf * local
	var r := shape.radius * xf.get_scale().x
	var base := rock_base.darkened(shape.base_dark * 0.6)
	var dark := base.darkened(0.32)
	var light := base.lightened(0.24 + shape.face_light)
	# Shade crescent = whole shape; body = shape ∩ (shape moved toward the light).
	Ink.polygon(canvas, outer, dark)
	var moved := PackedVector2Array()
	for p in outer:
		moved.append(p + LIGHT_DIR * r * 0.16)
	for poly in Geometry2D.intersect_polygons(outer, moved):
		_fill(canvas, poly, base)
	# Lit facet: the cap beyond a straight chord facing the light, tilted per rock.
	var tilt := LIGHT_DIR.rotated(float(shape.facet_start) * 0.35 - 0.5)
	var c := item.position + tilt * r * 0.12
	var t := tilt.orthogonal()
	var cap := PackedVector2Array([
		c - t * r * 3.0, c + t * r * 3.0, c + t * r * 3.0 + tilt * r * 3.0, c - t * r * 3.0 + tilt * r * 3.0])
	for poly in Geometry2D.intersect_polygons(outer, cap):
		_fill(canvas, poly, light)
	Ink.outline(canvas, outer, dark.darkened(0.35), 0.9)


static func _fill(canvas: CanvasItem, poly: PackedVector2Array, color: Color) -> void:
	Ink.fill(canvas, poly, color)


static func _chaikin(pts: PackedVector2Array, cut: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	for i in n:
		var a := pts[i]
		var b := pts[(i + 1) % n]
		out.append(a.lerp(b, cut))
		out.append(a.lerp(b, 1.0 - cut))
	return out
