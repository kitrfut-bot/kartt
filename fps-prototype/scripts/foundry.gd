extends RefCounted
## Two pouring bays flank the hot aisle. Geometry is batched once at level load.

const HEIGHT := 2.25
const STEEL := Color("445464")
const TRIM := Color("29333e")
const GOLD := Color("ffb929")
const WHITE := Color("fff8dd")
const RED := Color("cb4926")
const BLUE := Color("2989a3")
const SIGNS := preload("res://art/fonts/BarlowCondensed-Black.ttf")
const ATLAS := preload("res://art/harbor/steel.webp")
const QUAD := [Vector2(-1, 1), Vector2.ONE, Vector2(1, -1), Vector2(-1, 1), Vector2(1, -1), -Vector2.ONE]
enum Tile { PAINT, CONCRETE, BRICK, RIBS, WOOD, CANVAS, RUST, GLASS }
var _mesh := SurfaceTool.new()
var _glow := SurfaceTool.new()

static func spawns(side: float) -> Array[Vector3]:
	return [Vector3(3 * side, 0.1, 21 * side), Vector3(-4 * side, 0.1, 21 * side),
		Vector3(13 * side, 0.1, 21 * side), Vector3(-13 * side, 0.1, 21 * side)]

static func blocks() -> Array:
	var result := []
	for s: float in [-1.0, 1.0]:
		result.append_array([
			[Vector3(13 * s, HEIGHT / 2, 0), Vector3(7, HEIGHT, 10), 0.0, &"platform"],
			[Vector3(11 * s, HEIGHT + 0.55, s), Vector3(1.7, 1.1, 3), 0.0, &"cover"],
			[Vector3(2.4 * s, 2.8, 3.8 * s), Vector3(5.4, 5.6, 3.6), 0.0, &"furnace"],
			[Vector3(-2 * s, 0.6, 15.5 * s), Vector3(6, 1.2, 1), 0.0, &"cover"],
			[Vector3(7.6 * s, 1.3, 14 * s), Vector3(3.6, 2.6, 3), 0.0, &"cover"],
			[Vector3(-7.5 * s, 1.1, 9.5 * s), Vector3(2, 2.2, 3.5), 0.0, &"cover"],
			[Vector3(19.5 * s, 1.35, 8 * s), Vector3(3, 2.7, 5), 0.0, &"cover"],
			[Vector3(22 * s, 0.65, -4 * s), Vector3(4, 1.3, 1.4), 0.0, &"cover"],
			[Vector3(18.5 * s, 1.15, -15 * s), Vector3(3.2, 2.3, 3.2), 0.0, &"cover"],
		])
	return result

static func waypoints() -> Array:
	var points := [Vector3.ZERO]
	for s: float in [-1.0, 1.0]:
		points.append_array([Vector3(13.5 * s, HEIGHT, 0), Vector3(19 * s, 0, 0),
			Vector3(7 * s, 0, 6 * s), Vector3(-4 * s, 0, 8 * s),
			Vector3(0, 0, 19 * s), Vector3(13 * s, 0, 16 * s), Vector3(-14 * s, 0, 16 * s)])
	return points

func build(level: Node3D, layout: Array) -> void:
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	_glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b: Array in layout:
		var p: Vector3 = b[0]
		var size: Vector3 = b[1]
		match b[3]:
			&"platform":
				_deck(p, size, deg_to_rad(b[2]))
			&"cover":
				_crate(p, size)
			&"furnace":
				_furnace(level, p, size)
	_yard(level)
	for batch in [_mesh, _glow]:
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.89
		var part := MeshInstance3D.new()
		if batch == _glow:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mat.albedo_texture = ATLAS
		batch.index()
		part.material_override = mat
		part.mesh = batch.commit()
		level.add_child(part)

func _yard(level: Node3D) -> void:
	for x in range(-22, 24, 4):
		for z in range(-22, 24, 4):
			_face(Vector3(x, 0, z), Vector3.RIGHT * 2, Vector3.FORWARD * 2, Color("cbc6bd"), Tile.CONCRETE)
	for i in range(-24, 25, 4):
		_line(i, 0, 0.023, 48, STEEL)
		_line(0, i, 48, 0.023, STEEL)
	for s: float in [-1.0, 1.0]:
		_line(6.0 * s, 0, 0.16, 48, GOLD)
		_line(6.3 * s, 0, 0.06, 48, GOLD)
		_line(0, 18 * s, 47.8, 0.19, WHITE)
		_line(17.3 * s, 0, 0.1, 48, WHITE)
		for z in range(-23, 24, 2):
			_line(9.7 * s, z, 0.12, 1.2, WHITE)
		for x in [-13, 13]:
			_line(x, 13.5 * s, 5, 0.18, GOLD)
			for k in 2:
				for side: float in [-1.0, 1.0]:
					var arrow := Vector3(x + side * 0.54, 0.01, s * (15 + k * 0.9))
					var axis := Vector3(0.54, 0, s * side * 0.32)
					_face(arrow, axis, axis.cross(Vector3.UP) * -0.2, WHITE)
		_stack(Vector3(-9 * s, 0, 30 * s), 21)
		_stack(Vector3(-14 * s, 0, 30 * s), 17)
		_stack(Vector3(32 * s, 0, 9 * s), 23)
		for wall in [0, 1]:
			var basis := Basis(Vector3.UP, wall * PI / 2 + (PI if s == 1 else 0.0))
			_factory(level, basis, 1 if wall == 0 else 2)
		# Twin crane rails and braced cross-members above the casting floor.
		var rail := Vector3(0, 8, s * 1.3)
		_box(rail, Vector3(50, 0.6, 0.35), GOLD)
		_box(rail + Vector3.DOWN * 0.35, Vector3(50, 0.13, 0.56), TRIM)
		_box(rail + Vector3.UP * 1.8, Vector3(50, 0.21, 0.32), GOLD)
		for x in range(-23, 24, 2):
			var tilt := 0.88 if posmod(x, 4) == 1 else -0.88
			_box(rail + Vector3(x, 1, 0), Vector3(0.16, 2.54, 0.17), GOLD, Tile.PAINT, Basis(Vector3.BACK, tilt))
	_box(Vector3(0, 8.4, 0), Vector3(50, 0.18, 2.5), STEEL)

func _factory(level: Node3D, basis: Basis, bay: int) -> void:
	var height := 10.0 if bay == 1 else 7.5
	for x in range(-21, 24, 6):
		_box(basis * Vector3(x, 2.5, -24.5), Vector3(6, 5, 1), WHITE, Tile.BRICK, basis)
		_box(basis * Vector3(x, 0.85, -24.39), Vector3(6, 1.7, 0.82), STEEL, Tile.CONCRETE, basis)
		_box(basis * Vector3(x, 4.1, -24.38), Vector3(5.9, 1.4, 0.8), WHITE, Tile.GLASS, basis)
		_box(basis * Vector3(x, height - 2.6, -26), Vector3(6, 5.2, 3), STEEL, Tile.RIBS, basis)
		_box(basis * Vector3(x, height, -26), Vector3(6, 0.25, 3.8), TRIM, Tile.PAINT, basis)
		_box(basis * Vector3(x - 3, height / 2, -24.2), Vector3(0.32, height, 0.7), TRIM, Tile.PAINT, basis)
		_box(basis * Vector3(x, 3.1, -24), Vector3(1.85, 0.13, 0.22), WHITE, Tile.PAINT, basis, _glow)
	_box(basis * Vector3(0, 5, -24.1), Vector3(48, 0.25, 0.95), RED, Tile.PAINT, basis)
	_box(basis * Vector3(0, 6.3, -24.24), Vector3(14, 2.2, 0.96), RED if bay == 1 else BLUE, Tile.RUST, basis)
	_sign(level, "F O U N D R Y   /   0%d" % bay, basis * Vector3(0, 6.3, -23.73), basis, 0.022)

	if bay == 1:
		for s: float in [-1.0, 1.0]:
			_box(basis * Vector3(13 * s, 7.3, -24.42), Vector3(10.5, 2.6, 0.32), WHITE, Tile.GLASS, basis)
			_box(basis * Vector3(13 * s, 5.8, -24.2), Vector3(11, 0.25, 1.2), TRIM, Tile.PAINT, basis)
	else:
		# Crane supports outside the playable perimeter.
		_box(basis * Vector3(0, 9.3, -25), Vector3(3.55, 3.55, 1.9), STEEL, Tile.RIBS, basis)
		_box(basis * Vector3(0, 11.15, -25), Vector3(4, 0.32, 2.5), GOLD, Tile.PAINT, basis)

func _stack(p: Vector3, h: int) -> void:
	for y in range(6, h, 2):
		var col := RED if y < h - 6 or (h - y) % 4 < 2 else WHITE
		var r := 1.65 - y * 0.04
		for i in 12:
			var basis := Basis(Vector3.UP, TAU * i / 12)
			_face(p + basis * Vector3(0, y + 1, r), basis.x * r * 0.269, Vector3.UP * 1.05, col, Tile.RUST)
			_face(p + basis * Vector3(0, y, r + 0.06), basis.x * (r + 0.06) * 0.269, Vector3.UP * 0.13, TRIM)
			if y == h - 1:
				_face(p + basis * Vector3(0, y + 2, r + 0.04), basis.x * (r + 0.04) * 0.269, Vector3.UP * 0.2, TRIM)

func _line(x: float, z: float, w: float, d: float, col: Color) -> void:
	_face(Vector3(x, 0.008 if col != STEEL else 0.002, z), Vector3.RIGHT * w / 2, Vector3.FORWARD * d / 2, col)

func _deck(p: Vector3, size: Vector3, angle: float) -> void:
	var basis := Basis(Vector3.RIGHT, angle)
	_box(p, size, STEEL, Tile.RIBS, basis)
	for s: float in [-1.0, 1.0]:
		_box(p + basis * Vector3(s * (size.x / 2 - 0.11), size.y / 2, 0), Vector3(0.22, 0.035, size.z), GOLD, Tile.PAINT, basis)
		if is_zero_approx(angle):
			_box(p + Vector3(s * size.x / 2, 0.78, 0), Vector3(0.08, 0.42, size.z), GOLD)
	if not is_zero_approx(angle):
		for i in range(-7, 8):
			_box(p + basis * Vector3(0, size.y / 2, i * 0.52), Vector3(4.4, 0.042, 0.09), TRIM, Tile.PAINT, basis)

func _crate(p: Vector3, size: Vector3) -> void:
	var col := BLUE if p.x < 0 else RED
	if size.y < 1.5:
		col = GOLD
	_box(p, size, col, Tile.RIBS)
	for s: float in [-1.0, 1.0]:
		_box(p + Vector3.UP * s * (size.y / 2 - 0.08), Vector3(size.x + 0.04, 0.18, size.z + 0.04), TRIM)
		_box(p + Vector3.RIGHT * s * (size.x / 2 - 0.13), Vector3(0.14, size.y - 0.1, size.z + 0.05), STEEL)
		var front := p + Vector3(0, 0, s * (size.z / 2 + 0.01))
		if size.y < 1.5:
			var count := floori((size.x - 0.7) / 0.54)
			for n in count:
				var mid := front + Vector3.RIGHT * (n - (count - 1) / 2.0) * 0.54
				_face(mid, Vector3.RIGHT * s * 0.14, Vector3(0.18, 0.34, 0), TRIM)
		else:
			_box(front, Vector3(size.x * 0.73, 0.13, 0.025), WHITE)
			for x: float in [-1.0, 1.0]:
				_box(front + Vector3.RIGHT * size.x * 0.23 * x, Vector3(0.085, size.y * 0.91, 0.05), STEEL)
			_box(front + Vector3(0, size.y * 0.28, 0), Vector3(0.48, 0.3, 0.03), GOLD)

func _furnace(level: Node3D, p: Vector3, size: Vector3) -> void:
	_box(p, size, STEEL, Tile.RUST)
	for s: float in [-1.0, 1.0]:
		_box(p + Vector3(s * 2.4, 0, 0), Vector3(0.4, 5.52, 3.68), RED)
		_box(p + Vector3(0, 2.49 * s, 0), Vector3(5.46, 0.63, 3.7), TRIM)
		for i in 5:
			var slot := p + Vector3(0, -1.73 + i * 0.21, 1.81 * s)
			_box(slot, Vector3(3.85, 0.12, 0.03), Color("ff6729").lerp(GOLD, i / 4.0), Tile.PAINT, Basis.IDENTITY, _glow)
		_sign(level, "0%d" % (1 if p.x > 0 else 2), p + Vector3(0, 0.66, 1.83 * s), Basis(Vector3.UP, PI if s < 0 else 0.0), 0.047)

func _sign(level: Node3D, text: String, p: Vector3, basis: Basis, scale: float) -> void:
	var sign := Label3D.new()
	sign.font = SIGNS
	sign.font_size = 72
	sign.pixel_size = scale
	sign.outline_size = 0
	sign.modulate = WHITE
	sign.text = text
	sign.transform = Transform3D(basis, p)
	level.add_child(sign)

func _box(p: Vector3, size: Vector3, col: Color, tile := Tile.PAINT, basis := Basis.IDENTITY, batch: SurfaceTool = _mesh) -> void:
	var half := basis.scaled_local(size / 2)
	for i in 3:
		var u := -half.z if i == 0 else half[(i + 1) % 3]
		var v := half.y if i == 0 else half[(i + 2) % 3]
		_face(p + half[i], u, v, col, tile, batch)
		_face(p - half[i], -u, v, col, tile, batch)

func _face(p: Vector3, u: Vector3, v: Vector3, col: Color, tile := Tile.PAINT, batch: SurfaceTool = _mesh) -> void:
	# Inset UVs keep neighboring atlas tiles out of the mipmapped edges.
	var uv := Vector2(tile % 4, floori(tile / 4.0)) * 0.25 + Vector2.ONE * 0.125
	var normal := u.cross(v).normalized()
	for corner: Vector2 in QUAD:
		batch.set_color(col.darkened(0.22) if corner.y < 0 and v.y > 0 else col)
		batch.set_uv(uv + corner * Vector2(0.116, -0.116))
		batch.set_normal(normal)
		batch.add_vertex(p + u * corner.x + v * corner.y)
