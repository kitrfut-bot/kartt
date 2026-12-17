extends Node3D

const Scenery := preload("res://scripts/maps/scenery.gd")
const Daylight := preload("res://scripts/maps/daylight.gd")
const BOUNDS := [Vector2(17.0, 21.0), Vector2(19.0, 18.0)]
const SPAWNS := [-1.1, 1.1, -3.3, 3.3]

var _bounds: Vector2
var _structure: StaticBody3D
var _frame := Transform3D.IDENTITY
var _art: Scenery

func build(index: int, server: bool) -> void:
	_bounds = BOUNDS[index]
	_structure = StaticBody3D.new()
	_structure.name = "Terrain"
	_structure.collision_layer = 1
	_structure.collision_mask = 0
	add_child(_structure)
	if not server:
		Daylight.install(self)
		_art = Scenery.new()
		_art.begin(self, _bounds, index)
	_block("deck", Vector3.DOWN*0.3, Vector3(2*_bounds.x, 0.6, 2*_bounds.y))
	for team in 2:
		_frame = Transform3D(Basis.IDENTITY if team == 0 else Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD), Vector3.ZERO)
		if _art:
			_art.side(_frame, team)
		_boundary()
		if index == 0:
			_breakwater()
		else:
			_switchyard()
		if _art:
			_art.finish(self, team)
	_art = null

func spawn_point(team: int, slot: int) -> Vector3:
	var dir := 1.0 if team == 0 else -1.0
	return Vector3(SPAWNS[slot] * dir, 0.05, (_bounds.y - 4.0) * dir)

func _boundary() -> void:
	_block("seawall", Vector3(0, 2.25, _bounds.y+0.25), Vector3(2*_bounds.x+1, 4.5, 0.5))
	_block("seawall", Vector3(_bounds.x+0.25, 2.25, 0), Vector3(0.5, 4.5, 2*_bounds.y))

func _breakwater() -> void:
	# Spawn screen → customs cabin, under the gantry, or up the freight stack.
	_block("freight", Vector3(0, 1.24, 10.5), Vector3(7.4, 2.48, 2.55))
	_block("freight", Vector3(9.0, 1.24, 7.5), Vector3(2.55, 2.48, 7.4))
	_block("crate", Vector3(9.0, 0.8, 12.1), Vector3(1.8, 1.6, 1.8))
	_block("crate", Vector3(9.0, 0.4, 13.9), Vector3(1.8, 0.8, 1.8))
	_block("crate", Vector3(13.6, 0.62, 6.6), Vector3(2.6, 1.24, 1.7))
	_block("crate", Vector3(5.3, 0.62, 4.8), Vector3(2.0, 1.24, 1.7))
	_block("crate", Vector3(2.8, 0.62, 1.6), Vector3(2.7, 1.24, 1.7))
	_block("crate", Vector3(-7.5, 0.62, 14.0), Vector3(2.2, 1.24, 1.7))
	_block("crate", Vector3(-12.4, 1.1, 0.0), Vector3(2.1, 2.2, 2.1))
	_block("crate", Vector3(-14.3, 0.62, 0.0), Vector3(1.7, 1.24, 2.1))
	# A sheltered cross-route with a waist-high window facing the central lane.
	_block("wall", Vector3(-13.3, 1.7, 7.6), Vector3(0.4, 3.4, 6.8))
	_block("wall", Vector3(-8.1, 0.62, 7.6), Vector3(0.4, 1.24, 6.8))
	for z in [5.1, 10.1]:
		_block("wall", Vector3(-8.1, 2.32, z), Vector3(0.4, 2.16, 1.8))
	_block("roof", Vector3(-10.7, 3.72, 7.6), Vector3(6.1, 0.64, 7.35))
	_block("office", Vector3(-10.7, 4.73, 7.6), Vector3(5.2, 1.38, 6.5))
	_block("gantry", Vector3(7.2, 3.6, 0), Vector3(1.55, 7.2, 1.55))
	_block("girder", Vector3(4.5, 7.7, 0), Vector3(9, 1, 1.6))

func _switchyard() -> void:
	# Raised arrivals concourse, two service rings and a sheltered interchange.
	_block("station", Vector3(0, 1.4, 7.85), Vector3(7.6, 2.8, 1.4))
	_block("crate", Vector3(7.65, 0.62, 10.0), Vector3(1.8, 1.24, 2.1))
	_block("wall", Vector3(-9.5, 1.8, 9), Vector3(1.05, 3.6, 6.3))
	_block("wall", Vector3(-14.45, 1.8, 9), Vector3(1.05, 3.6, 6.3))
	_block("roof", Vector3(-11.975, 4.05, 9), Vector3(6.6, 0.9, 7.4))
	_block("office", Vector3(-11.975, 5.19, 9), Vector3(5.7, 1.38, 6.55))
	_block("barrier", Vector3(-15.6, 0.62, 3.2), Vector3(4.2, 1.24, 0.95))
	_block("barrier", Vector3(13.8, 0.62, 8.8), Vector3(4.8, 1.24, 0.95))
	_block("crate", Vector3(15.3, 1.2, 0.75), Vector3(2.5, 2.4, 2.5))
	_silo(Vector3(8.65, 0, 1.6), 2.4, 5.4)
	_block("station", Vector3(3.45, 1.9, 2.5), Vector3(1.4, 3.8, 3.4))
	_block("station", Vector3(-3.45, 1.9, 3.45), Vector3(1.4, 3.8, 1.5))
	_block("roof", Vector3(0, 4.3, 2.35), Vector3(9.4, 1, 4.7))
	_block("joint", Vector3(3.45, 5.2, 0), Vector3(1.42, 0.8, 2))
	_block("coach", Vector3(6.1, 8.05, 0), Vector3(12, 2.5, 3.1))
	_block("girder", Vector3(12.0, 6.2, 0), Vector3(24, 1.2, 3.6))
	_block("barrier", Vector3(-1.2, 0.62, 1.15), Vector3(3.1, 1.24, 0.85))

func _block(kind: String, center: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_solid(shape, center)
	if _art:
		_art.block(kind, center, size)

func _silo(base: Vector3, radius: float, height: float) -> void:
	var shape := CylinderShape3D.new()
	shape.height = height
	shape.radius = radius
	_solid(shape, base+Vector3.UP*height*0.5)
	if _art:
		_art.silo(base, radius, height)

func _solid(shape: Shape3D, center: Vector3) -> void:
	var part := CollisionShape3D.new()
	part.shape = shape
	part.position = _frame * center
	_structure.add_child(part)
