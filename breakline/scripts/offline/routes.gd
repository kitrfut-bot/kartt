extends RefCounted

const Arena := preload("res://scripts/maps/arena.gd")
const CELL := 0.65
const CLEARANCE := 0.48

var _grid := AStarGrid2D.new()
var _cover: Dictionary = {}
var _dynamic: Dictionary = {}

func build(arena: Node3D, index: int) -> void:
	var bounds: Vector2 = Arena.BOUNDS[index]
	var extent := Vector2i(((bounds - Vector2.ONE * CLEARANCE) / CELL).floor())
	_grid.region = Rect2i(-extent, extent * 2 + Vector2i.ONE)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	for part: CollisionShape3D in arena.get_node("Terrain").get_children():
		var box := part.shape as BoxShape3D
		var cylinder := part.shape as CylinderShape3D
		if box:
			if part.position.y + box.size.y * 0.5 <= 0.01 or part.position.y - box.size.y * 0.5 > 1.85:
				continue
			_mark(_cover, part.position, Vector2(box.size.x, box.size.z) * 0.5)
		elif cylinder:
			_mark(_cover, part.position, Vector2.ONE * cylinder.radius, 0.0, true)
	for cell in _cover:
		_grid.set_point_solid(cell)

func update_walls(walls: Array) -> void:
	for cell in _dynamic:
		_grid.set_point_solid(cell, _cover.has(cell))
	_dynamic.clear()
	for wall in walls:
		_mark(_dynamic, wall.pos, Vector2(1.7, 0.2), wall.yaw)
	for cell in _dynamic:
		_grid.set_point_solid(cell)

func _mark(cells: Dictionary, pos: Vector3, half: Vector2, yaw := 0.0, round_shape := false) -> void:
	var center := Vector2(pos.x, pos.z)
	var padding := half + Vector2.ONE * CLEARANCE
	var radius := padding.length()
	var first := Vector2i(((center - Vector2.ONE * radius) / CELL).floor())
	var last := Vector2i(((center + Vector2.ONE * radius) / CELL).ceil())
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			var cell := Vector2i(x, z)
			if not _grid.region.has_point(cell):
				continue
			var relative := (Vector2(cell) * CELL - center).rotated(yaw).abs()
			if round_shape:
				if relative.length() <= padding.x:
					cells[cell] = true
			elif relative.x <= padding.x and relative.y <= padding.y:
				cells[cell] = true

func _free_near(pos: Vector3) -> Vector2i:
	var point := Vector2(pos.x, pos.z) / CELL
	var start := Vector2i(point.round())
	for r in range(0, 9):
		var best := INF
		var result := start
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				if maxi(absi(x), absi(z)) != r:
					continue
				var cell := start + Vector2i(x, z)
				if not _grid.region.has_point(cell) or _grid.is_point_solid(cell):
					continue
				var distance := point.distance_squared_to(Vector2(cell))
				if distance < best:
					best = distance
					result = cell
		if best < INF:
			return result
	return start

func path(from: Vector3, goal: Vector3) -> PackedVector3Array:
	var start := _free_near(from)
	var finish := _free_near(goal)
	var result := PackedVector3Array()
	if not _grid.region.has_point(start) or not _grid.region.has_point(finish):
		return result
	for cell in _grid.get_id_path(start, finish, true):
		result.append(Vector3(cell.x * CELL, 0, cell.y * CELL))
	return result
