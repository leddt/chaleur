extends RefCounted

## Collects MultiMesh instances (2x2 quad, transform + colour + custom data)
## and builds one MultiMeshInstance2D with a shader: one draw call per batch,
## instances drawn in insertion order.

var _xforms: Array[Transform2D] = []
var _colors := PackedColorArray()
var _customs := PackedColorArray()


func size() -> int:
	return _xforms.size()


## Disc / quad of half-size [param radius] centred on [param pos].
func add(pos: Vector2, radius: float, color: Color, custom: Color, angle: float = 0.0) -> void:
	_xforms.append(Transform2D(angle, Vector2(radius, radius), 0.0, pos))
	_colors.append(color)
	_customs.append(custom)


func build(node_name: String, shader: Shader) -> MultiMeshInstance2D:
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
	mm.instance_count = _xforms.size()
	for i in _xforms.size():
		mm.set_instance_transform_2d(i, _xforms[i])
		mm.set_instance_color(i, _colors[i])
		mm.set_instance_custom_data(i, _customs[i])
	node.multimesh = mm
	return node
