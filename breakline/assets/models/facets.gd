extends RefCounted

# Bake each rigid part once. The palette and normals are stored per vertex.
static var _meshes: Dictionary = {}
static var _material: StandardMaterial3D
static var _light: StandardMaterial3D

var _solid := SurfaceTool.new()
var _neon := SurfaceTool.new()
var _surface: SurfaceTool
var _has_glow := false
var _has_solid := false


static func attach(parent: Node3D, key: String, build: Callable) -> MeshInstance3D:
	if not _meshes.has(key):
		var builder := new()
		build.call(builder)
		_meshes[key] = builder._finish()
	var part := MeshInstance3D.new()
	part.name = key
	part.mesh = _meshes[key]
	parent.add_child(part)
	return part


func _init() -> void:
	_solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	_neon.begin(Mesh.PRIMITIVE_TRIANGLES)
	if not _material:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.77
		_material.metallic_specular = 0.27
		_light = _material.duplicate()
		_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _finish() -> ArrayMesh:
	var result := ArrayMesh.new()
	if _has_solid:
		_solid.set_material(_material)
		_solid.index()
		_solid.commit(result)
	if _has_glow:
		_neon.set_material(_light)
		_neon.index()
		_neon.commit(result)
	return result


func _paint(color: Color) -> void:
	# Alpha zero marks luminous details, not transparency.
	if color.a == 0:
		_surface = _neon
		_has_glow = true
	else:
		_surface = _solid
		_has_solid = true
	_surface.set_color(Color(color, 1))


func _tri(a: Vector3, b: Vector3, c: Vector3) -> void:
	_surface.set_normal((b - a).cross(c - a).normalized())
	_surface.add_vertex(a)
	_surface.add_vertex(c)
	_surface.add_vertex(b)


func _join(lower: PackedVector3Array, upper: PackedVector3Array) -> void:
	for i in lower.size():
		var j := (i + 1) % lower.size()
		_tri(lower[i], upper[i], upper[j])
		_tri(lower[i], upper[j], lower[j])


func _cap(points: PackedVector3Array, top: bool) -> void:
	if top:
		points = points.duplicate()
		points.reverse()
	for i in range(1, points.size() - 1):
		_tri(points[0], points[i], points[i + 1])


func box(color: Color, center: Vector3, size: Vector3, rotation := Vector3.ZERO, cut := 0.0) -> void:
	_paint(color)
	var half := size * 0.5
	var x := half.x
	var z := half.z
	var shape := [Vector2(-x,-z), Vector2(x,-z), Vector2(x,z), Vector2(-x,z)]
	if cut > 0:
		var edge := minf(cut, minf(x,z) * 0.85)
		shape = [Vector2(-x+edge,-z), Vector2(x-edge,-z), Vector2(x,-z+edge),
			Vector2(x,z-edge), Vector2(x-edge,z), Vector2(-x+edge,z),
			Vector2(-x,z-edge), Vector2(-x,-z+edge)]
	var basis := Basis.from_euler(rotation)
	var bottom := PackedVector3Array()
	var top := PackedVector3Array()
	for p in shape:
		bottom.append(center + basis * Vector3(p.x,-half.y,p.y))
		top.append(center + basis * Vector3(p.x,half.y,p.y))
	_cap(bottom, false)
	_join(bottom, top)
	_cap(top, true)


# Cross sections: [height, width, depth, optional Z offset, optional X offset, optional band color].
func loft(color: Color, rings: Array, sides := 10, center := Vector3.ZERO, rotation := Vector3.ZERO) -> void:
	_paint(color)
	var basis := Basis.from_euler(rotation)
	var last := PackedVector3Array()
	for ring in rings:
		var row := PackedVector3Array()
		var z := float(ring[3]) if ring.size() > 3 else 0.0
		var x := float(ring[4]) if ring.size() > 4 else 0.0
		if ring.size() > 5:
			_paint(ring[5])
		for i in sides:
			var a := TAU * (float(i) + 0.5) / sides
			var point := Vector3(x + sin(a) * ring[1] * 0.5, ring[0], z - cos(a) * ring[2] * 0.5)
			row.append(center + basis * point)
		if last.is_empty():
			_cap(row, false)
		else:
			_join(last, row)
		last = row
	_cap(last, true)


func plate(color: Color, xy: Array, depth: float, center := Vector3.ZERO, rotation := Vector3.ZERO) -> void:
	_paint(color)
	var outline := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		outline.append(Vector2(xy[i], xy[i + 1]))
	if Geometry2D.is_polygon_clockwise(outline):
		outline.reverse()
	var basis := Basis.from_euler(rotation)
	var front := PackedVector3Array()
	var back := PackedVector3Array()
	for p in outline:
		front.append(center + basis * Vector3(p.x,p.y,-depth * 0.5))
		back.append(center + basis * Vector3(p.x,p.y,depth * 0.5))
	var indices := Geometry2D.triangulate_polygon(outline)
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		_tri(front[a], front[c], front[b])
		_tri(back[a], back[b], back[c])
	_join(back, front)


func quad(color: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_paint(color)
	_tri(a, b, c)
	_tri(a, c, d)
