extends Node2D

## Scenery: tree shadows, rocks and bleachers drawn once; tree canopies and
## crowds are animated MultiMesh dots (foliage sway, crowd bob).

const FOLIAGE_SHADER := preload("res://presentation/board/shaders/foliage_dots.gdshader")
const CROWD_SHADER := preload("res://presentation/board/shaders/crowd_dots.gdshader")
const SMOKE := Color(0.431, 0.416, 0.373)
const CARDBOARD_DARK := Color(0.784, 0.745, 0.659)
const INK := Color(0.090, 0.094, 0.106)

var _model: TrackModel


## One animated disc of a MultiMesh (custom = shader INSTANCE_CUSTOM).
class Dot:
	extends RefCounted

	var pos: Vector2
	var radius: float
	var color: Color
	var custom: Color

	func _init(p_pos: Vector2, p_radius: float, p_color: Color, p_custom: Color) -> void:
		pos = p_pos
		radius = p_radius
		color = p_color
		custom = p_custom


func setup(model: TrackModel) -> void:
	_model = model
	for child in get_children():
		child.queue_free()
	add_child(preload("res://presentation/board/paint_canvas.gd").new(_draw_static, "Static"))
	add_child(_dots_node("Foliage", FOLIAGE_SHADER, _foliage_dots()))
	add_child(_dots_node("Crowd", CROWD_SHADER, _crowd_dots()))


func _draw_static(canvas: CanvasItem) -> void:
	for item in _model.decorations:
		match item.type:
			TrackDecor.ROCK:
				_draw_rock(canvas, item.xform(), TrackDecor.rock_shape(item))
			TrackDecor.BLEACHERS:
				_draw_bleachers(canvas, item.xform(), TrackDecor.bleacher_shape(item))
			_:
				_draw_tree_shadow(canvas, item.xform(), TrackDecor.tree_shape(item))


func _draw_tree_shadow(canvas: CanvasItem, xf: Transform2D, shape: TrackDecor.TreeShape) -> void:
	var col := _model.style.vegetation_a.lerp(_model.style.vegetation_b, 0.75).darkened(0.55)
	col.a = 0.5
	var s := xf.get_scale().x
	canvas.draw_circle(xf * Vector2(3.0, 4.5), shape.canopy_radius * 0.98 * s, col, true, -1.0, true)


func _draw_rock(canvas: CanvasItem, xf: Transform2D, shape: TrackDecor.RockShape) -> void:
	var verts := PackedVector2Array()
	for i in shape.radii.size():
		var ang := shape.rotation + TAU * float(i) / float(shape.radii.size())
		verts.append(Vector2(cos(ang), sin(ang)) * shape.radii[i])
	var shadow := PackedVector2Array()
	var outer := PackedVector2Array()
	var inset := PackedVector2Array()
	for v in verts:
		shadow.append(xf * v + Vector2(2.0, 3.0))
		outer.append(xf * v)
		inset.append(xf * (v * 0.78))
	var base := SMOKE.darkened(shape.base_dark)
	canvas.draw_colored_polygon(shadow, Color(0, 0, 0, 0.3))
	canvas.draw_colored_polygon(outer, base)
	canvas.draw_colored_polygon(inset, base.lightened(shape.face_light))
	var facet := PackedVector2Array([xf * (verts[shape.facet_start] * 0.15)])
	for k in mini(3, verts.size()):
		facet.append(xf * verts[(shape.facet_start + k) % verts.size()])
	var highlight := CARDBOARD_DARK.darkened(0.15)
	highlight.a = 0.55
	canvas.draw_colored_polygon(facet, highlight)
	outer.append(outer[0])
	canvas.draw_polyline(outer, base.darkened(0.28), 1.4, true)


func _draw_bleachers(canvas: CanvasItem, xf: Transform2D, shape: TrackDecor.BleacherShape) -> void:
	var hx := shape.width * 0.5
	var hy := shape.depth * 0.5
	var concrete := SMOKE.lightened(0.22 + shape.base_tint)
	var seam := concrete.darkened(0.22)
	var rim := CARDBOARD_DARK.darkened(0.12)
	var base := _quad(xf, Vector2(-hx, -hy), Vector2(hx, hy))
	var shadow := PackedVector2Array()
	for p in base:
		shadow.append(p + Vector2(3.0, 4.0))
	canvas.draw_colored_polygon(shadow, Color(0, 0, 0, 0.3))
	canvas.draw_colored_polygon(base, concrete.darkened(0.05))
	for t in shape.tiers:
		var y0 := -hy + float(t) * TrackDecor.BLEACHER_TIER_DEPTH
		var y1 := y0 + TrackDecor.BLEACHER_TIER_DEPTH
		var shade := shape.tier_shades[t]
		var band := concrete.lightened(shade) if shade >= 0.0 else concrete.darkened(-shade)
		canvas.draw_colored_polygon(_quad(xf, Vector2(-hx + 1.0, y0 + 0.6), Vector2(hx - 1.0, y1 - 0.6)), band)
		canvas.draw_line(xf * Vector2(-hx + 1.0, y1 - 0.6), xf * Vector2(hx - 1.0, y1 - 0.6), seam, 1.2, true)
	var outline := base.duplicate()
	outline.append(base[0])
	canvas.draw_polyline(outline, rim, 1.6, true)
	canvas.draw_line(xf * Vector2(-hx, hy), xf * Vector2(hx, hy), rim.darkened(0.15), 2.0, true)


static func _quad(xf: Transform2D, a: Vector2, b: Vector2) -> PackedVector2Array:
	return PackedVector2Array([xf * a, xf * Vector2(b.x, a.y), xf * b, xf * Vector2(a.x, b.y)])


## Canopy blobs: custom = (phase, -, sway amplitude).
func _foliage_dots() -> Array[Dot]:
	var dots: Array[Dot] = []
	var va := _model.style.vegetation_a
	var vb := _model.style.vegetation_b
	for item in _model.decorations:
		if item.type != TrackDecor.TREE:
			continue
		var shape := TrackDecor.tree_shape(item)
		var xf := item.xform()
		var s := xf.get_scale().x
		for i in shape.blobs.size():
			var b := shape.blobs[i]
			var mix := clampf(0.5 + b.light * 0.9 - b.dark * 0.9, 0.0, 1.0)
			var tint := va.lerp(vb, 0.55) if i == 0 else va.lerp(vb, mix)
			var r := maxf(b.radius, 0.5)
			var local := Vector2(cos(b.angle), sin(b.angle)) * b.dist
			dots.append(Dot.new(xf * local, r * s, tint, Color(b.phase, 0.0, 2.2 / r, 0.0)))
		var hi_r := shape.canopy_radius * 0.22
		var hi := Vector2(cos(shape.highlight_angle), sin(shape.highlight_angle)) * shape.canopy_radius * 0.28
		var hi_col := va.lerp(vb, 0.15).lightened(0.12)
		hi_col.a = 0.55
		dots.append(Dot.new(xf * hi, hi_r * s, hi_col, Color(shape.highlight_angle, 0.0, 2.2 / maxf(hi_r, 0.5), 0.0)))
	return dots


## Spectators: custom = (phase, bob, wobble amplitude).
func _crowd_dots() -> Array[Dot]:
	var dots: Array[Dot] = []
	for item in _model.decorations:
		if item.type != TrackDecor.BLEACHERS:
			continue
		var xf := item.xform()
		for spec in TrackDecor.bleacher_shape(item).spectators:
			var r := maxf(spec.radius, 0.35)
			var col := INK.lightened(spec.shade)
			col.a = 0.82
			dots.append(Dot.new(xf * spec.pos, r, col, Color(spec.phase, spec.bob, 0.32 * spec.bob / r, 0.0)))
	return dots


static func _dots_node(node_name: String, shader: Shader, dots: Array[Dot]) -> MultiMeshInstance2D:
	var node := MultiMeshInstance2D.new()
	node.name = node_name
	var mat := ShaderMaterial.new()
	mat.shader = shader
	node.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	mm.mesh = quad
	mm.instance_count = dots.size()
	for i in dots.size():
		var d := dots[i]
		mm.set_instance_transform_2d(i, Transform2D(0.0, Vector2(d.radius, d.radius), 0.0, d.pos))
		mm.set_instance_color(i, d.color)
		mm.set_instance_custom_data(i, d.custom)
	node.multimesh = mm
	return node
