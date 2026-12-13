extends RefCounted

## Tree canopies: every blob of every tree in one MultiMesh, in four global
## passes (silhouette, shade, light, body; see canopy.gdshader) so a clump
## of overlapping canopies reads as one flat vector mass with its highlight on
## the outer lit edge. Colours are uniforms (TrackStyle vegetation a / b).

const DecorBatch := preload("res://presentation/board/decor_batch.gd")
const Ink := preload("res://presentation/board/ink.gd")
const SHADER := preload("res://presentation/board/shaders/canopy.gdshader")

const LIGHT_DIR := Vector2(-0.55, -0.83)
const LIGHT_TINT := Color("e9e4a6")
## Keyline around the clump (world units at scale 1).
const KEYLINE := 1.6
## Sway amplitude (world units at scale 1; scales with the tree).
const SWAY := 1.2
const PASSES := 4


## One canopy disc (world units); tone.r = vegetation a -> b mix.
class Blob:
	extends RefCounted

	var pos: Vector2
	var radius: float
	var scale: float
	var phase: float
	var tone: Color


static func build(model: TrackModel) -> MultiMeshInstance2D:
	var blobs: Array[Blob] = []
	for item in model.decorations:
		if item.type == TrackDecor.TREE:
			_collect(blobs, item)
	var batch := DecorBatch.new()
	for pass_index in PASSES:
		for b in blobs:
			var r := b.radius + (KEYLINE * b.scale if pass_index == 0 else 0.0)
			batch.add(b.pos, r, b.tone, Color(b.phase, float(pass_index), SWAY * b.scale / r, 0.0))
	var node := batch.build("Canopies", SHADER)
	restyle(node.material as ShaderMaterial, model.style)
	return node


## Vegetation colours (uniforms only).
static func restyle(mat: ShaderMaterial, style: TrackStyle) -> void:
	var va := style.vegetation_a
	var vb := style.vegetation_b
	mat.set_shader_parameter(&"veg_a", va)
	mat.set_shader_parameter(&"veg_b", vb)
	mat.set_shader_parameter(&"light_color", va.lerp(LIGHT_TINT, 0.3).lightened(0.08))
	mat.set_shader_parameter(&"shade_color", vb.darkened(0.22))
	mat.set_shader_parameter(&"keyline_color", vb.darkened(0.45))
	mat.set_shader_parameter(&"light_dir", LIGHT_DIR)


## Canopy disc of [param b] in its tree's local frame: xy = centre, z = radius.
static func blob_local(b: TrackDecor.Blob) -> Vector3:
	var c := Vector2.from_angle(b.angle) * b.dist * 0.85
	return Vector3(c.x, c.y, maxf(b.radius * 0.92, 0.5))


## Flat preview of one tree (editor ghost, palette swatch): the silhouette
## keyline, then the body discs in the tree's tone. Draw it in a CanvasGroup
## for a translucent ghost (overlaps must not stack).
static func draw_preview(canvas: CanvasItem, item: TrackDecor.Item, style: TrackStyle) -> void:
	var shape := TrackDecor.tree_shape(item)
	var xf := item.xform()
	var s := xf.get_scale().x
	var body := style.vegetation_a.lerp(style.vegetation_b, _tree_tone(shape))
	for b in shape.blobs:
		var d := blob_local(b)
		Ink.circle(canvas, xf * Vector2(d.x, d.y), (d.z + KEYLINE) * s, style.vegetation_b.darkened(0.45))
	for b in shape.blobs:
		var d := blob_local(b)
		Ink.circle(canvas, xf * Vector2(d.x, d.y), d.z * s, body)


static func _collect(out: Array[Blob], item: TrackDecor.Item) -> void:
	var shape := TrackDecor.tree_shape(item)
	var xf := item.xform()
	var s := xf.get_scale().x
	var tone := _tree_tone(shape)
	for b in shape.blobs:
		var d := blob_local(b)
		var blob := Blob.new()
		blob.pos = xf * Vector2(d.x, d.y)
		blob.radius = d.z * s
		blob.scale = s
		blob.phase = shape.highlight_angle
		blob.tone = Color(clampf(tone + (b.dark - b.light) * 0.15, 0.0, 1.0), 0.0, 0.0)
		out.append(blob)


## One body tone per tree (vegetation a -> b; blobs only nuance it slightly).
static func _tree_tone(shape: TrackDecor.TreeShape) -> float:
	return 0.35 + 0.3 * fposmod(shape.highlight_angle * 0.37, 1.0)
