extends RefCounted
## Profile lofts and curved surfaces. Bake each rigid assembly to one indexed surface.
## Art coordinates are (right, up, forward); the camera faces -Z.

const UNIT := 0.01
# Alpha indexes material families in finish.gdshader. Only the transient burst uses FF.
const CANVAS := Color("716d520a")
const TWILL := Color("655f440a")
const THREAD := Color("aa96690a")
const HIDE := Color("5639261e")
const SUEDE := Color("6f51371e")
const LEATHER := Color("2f241f23")
const RUBBER := Color("1e1d1b29")
const CARBON := Color("282a293c")
const GRAPHITE := Color("4042403c")
const WALNUT := Color("703c2261")
const OIL := Color("5c302061")
const OLIVE := Color("676b427b")
const MOSS := Color("484d347b")
const INK := Color("10111324")
const STEEL := Color("3a4046a8")
const BLUE := Color("242831ab")
const GLASS := Color("152325df")

static var _finish: ShaderMaterial
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()
var _wear := PackedVector2Array()
var _indices := PackedInt32Array()

static func finish() -> ShaderMaterial:
	if not _finish:
		_finish = ShaderMaterial.new()
		_finish.shader = preload("res://art/viewmodels/finish.gdshader")
		_finish.set_shader_parameter("surfaces", preload("res://art/viewmodels/surfaces.png"))
	return _finish

func bake() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _wear
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, finish())
	return mesh

# Polygon vertices follow the outward normal. Godot's front faces wind clockwise.
func face(points: PackedVector3Array, color: Color, wear := 0.0) -> void:
	var start := _points.size()
	var n := (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := n.cross(u)
	for p in points:
		_points.append(p * UNIT)
		_normals.append(n)
		_colors.append(color)
		_uvs.append(Vector2(p.dot(u), p.dot(v)) * 0.065)
		_wear.append(Vector2(wear, 0))
	for i in range(2, points.size()):
		_indices.append(start)
		_indices.append(start + i)
		_indices.append(start + i - 1)

func bridge(a: PackedVector3Array, b: PackedVector3Array, color: Color, wear := 0.0) -> void:
	for i in a.size():
		face([a[i - 1], a[i], b[i], b[i - 1]], color, wear)

# Convex silhouette in (forward, up), wound counter-clockwise.
func panel(shape: PackedVector2Array, width: float, color: Color, bevel := 0.0, x := 0.0) -> void:
	var inset := PackedVector2Array()
	if bevel > 0.0:
		for i in shape.size():
			var a := (shape[i] - shape[i - 1]).normalized()
			var b := (shape[(i + 1) % shape.size()] - shape[i]).normalized()
			var bisector := (a + b) * bevel / maxf(0.1, 1.0 + a.dot(b))
			inset.append(shape[i] + Vector2(-bisector.y, bisector.x))
	var left := _profile(shape, x - width * 0.5 + bevel)
	var right := _profile(shape, x + width * 0.5 - bevel)
	bridge(left, right, color)
	if bevel > 0.0:
		var a := _profile(inset, x - width * 0.5)
		var b := _profile(inset, x + width * 0.5)
		bridge(a, left, color, 1.0)
		bridge(right, b, color, 1.0)
		left = a
		right = b
	left.reverse()
	face(left, color)
	face(right, color)

func _profile(shape: PackedVector2Array, x: float) -> PackedVector3Array:
	var result := PackedVector3Array()
	for p in shape:
		result.append(Vector3(x, p.y, -p.x))
	return result

func block(a: float, b: float, low: float, high: float, width: float, color: Color,
		bevel := 0.0, lean := 0.0, x := 0.0) -> void:
	if bevel >= 0.45 and minf(b - a, high - low) > 3.5 * bevel:
		var cut := bevel * 1.15
		var shift := lean * cut / (high - low)
		panel([Vector2(a + cut, low), Vector2(b - cut, low),
				Vector2(b + shift, low + cut), Vector2(b + lean - shift, high - cut),
				Vector2(b + lean - cut, high), Vector2(a + lean + cut, high),
				Vector2(a + lean - shift, high - cut), Vector2(a + shift, low + cut)],
				width, color, bevel, x)
	else:
		panel([Vector2(a, low), Vector2(b, low), Vector2(b + lean, high), Vector2(a + lean, high)],
				width, color, bevel, x)

func rod(a: Vector3, b: Vector3, radius_a: float, radius_b: float, color: Color,
		sides := 12, squash := 1.0) -> void:
	var axis := (b - a).normalized()
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.95 else Vector3.RIGHT).normalized()
	var v := axis.cross(u) * squash
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	for i in sides:
		var angle := TAU * (i + 0.5) / sides
		var offset := cos(angle) * u + sin(angle) * v
		left.append(a + offset * radius_a)
		right.append(b + offset * radius_b)
	_round_bridge(left, right, color)
	left.reverse()
	face(left, color)
	face(right, color)

func band(a: float, b: float, y: float, radius: float, color: Color, sides := 12) -> void:
	rod(Vector3(0, y, -a), Vector3(0, y, -b), radius, radius, color, sides)

# Only join consecutive rings: the preceding bridge supplies the normals at the seam.
func _round_bridge(a: PackedVector3Array, b: PackedVector3Array, color: Color, join := false) -> void:
	var start := _points.size()
	bridge(a, b, color)
	for i in a.size():
		var here := start + 4 * i
		var next := start + 4 * ((i + 1) % a.size())
		var normal := (_normals[here + 1] + _normals[next]).normalized()
		_normals[here + 1] = normal
		_normals[here + 2] = normal
		_normals[next] = normal
		_normals[next + 3] = normal
	if join:
		var prior := start - 4 * a.size()
		for i in a.size():
			var here := start + 4 * i
			var past := prior + 4 * i
			for j in 2:
				var blended := (_normals[here + j] + _normals[past + 3 - j]).normalized()
				_normals[here + j] = blended
				_normals[past + 3 - j] = blended

# Each section is (forward, height, horizontal radius, vertical radius).
func loft(sections: Array[Vector4], color: Color, sides := 16, smooth := false) -> void:
	var previous := PackedVector3Array()
	for j in sections.size():
		var section := sections[j]
		var ring := PackedVector3Array()
		for i in sides:
			var angle := TAU * (i + 0.5) / sides
			ring.append(Vector3(section.z * sin(angle), section.y + section.w * cos(angle), -section.x))
		if previous.is_empty():
			var cap := ring.duplicate()
			cap.reverse()
			face(cap, color)
		else:
			_round_bridge(previous, ring, color, smooth and j > 1)
		previous = ring
	face(previous, color)
