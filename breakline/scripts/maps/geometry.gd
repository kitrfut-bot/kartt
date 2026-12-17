extends RefCounted

# One indexed surface per static cluster, including trim and face markings.
var frame := Transform3D.IDENTITY
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var i := _vertices.size()
	var normal := frame.basis * (b - a).cross(c - a).normalized()
	for vertex: Vector3 in [a, b, c, d]:
		_vertices.append(frame * vertex)
		_normals.append(normal)
		_colors.append(color)
	_indices.append_array(PackedInt32Array([i, i + 2, i + 1, i, i + 3, i + 2]))

func box(center: Vector3, size: Vector3, color: Color, basis := Basis.IDENTITY) -> void:
	var a := basis.x * size.x * 0.5
	var b := basis.y * size.y * 0.5
	var c := basis.z * size.z * 0.5
	for i in 3:
		var p := center + c
		var q := center - c
		quad(p-a-b, p+a-b, p+a+b, p-a+b, color)
		quad(q-a-b, q-a+b, q+a+b, q+a-b, color)
		var t := a
		a = b
		b = c
		c = t

func beam(a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var axis := (b - a).normalized()
	var up := Vector3.UP if absf(axis.y) < 0.99 else Vector3.RIGHT
	box((a+b)*0.5, Vector3(width, width, a.distance_to(b)), color, Basis.looking_at(axis, up))

func ring(center: Vector3, radius: float, inner: float, color: Color, start := 0.0, end := TAU, count := 64) -> void:
	var p := Vector3.RIGHT.rotated(Vector3.UP, start)
	for i in count:
		var q := Vector3.RIGHT.rotated(Vector3.UP, lerpf(start, end, float(i+1)/count))
		quad(center+p*radius, center+q*radius, center+q*inner, center+p*inner, color)
		p = q

func cylinder(base: Vector3, radius: float, height: float, color: Color, count := 16) -> void:
	var p := base + Vector3.RIGHT * radius
	var up := Vector3.UP * height
	for i in count:
		var q := base + Vector3.RIGHT.rotated(Vector3.UP, TAU * (i+1) / count) * radius
		quad(p, q, q+up, p+up, color)
		p = q
	ring(base+up, radius, 0.0, color, 0, TAU, count)

func attach(parent: Node, label: String, lit := true, casts := true) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.83
	if not lit:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = mat
	if not casts:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node
