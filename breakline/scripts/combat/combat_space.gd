extends SubViewport

const Fighter := preload("res://scripts/combat/fighter.gd")
const Arena := preload("res://scenes/maps/arena.tscn")
const WALL_SIZE := Vector3(3.4, 2.3, 0.4)
const WORLD := 1
const HULLS := 2
const HITBOXES := 4

var arena: Node3D
var barriers: Array = []
var projectiles: Array = []
var wall_shape := BoxShape3D.new()
var rng := RandomNumberGenerator.new()

func _init() -> void:
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	size = Vector2i(2, 2)
	wall_shape.size = WALL_SIZE

func setup(index: int) -> void:
	arena = Arena.instantiate()
	add_child(arena)
	arena.build(index, true)

func clear_equipment() -> void:
	for wall in barriers:
		wall.body.queue_free()
	barriers.clear()
	projectiles.clear()

func _world_ray(start: Vector3, end: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(start, end, WORLD)
	ray.hit_from_inside = true
	return arena.get_world_3d().direct_space_state.intersect_ray(ray)

func visible_between(start: Vector3, end: Vector3) -> bool:
	return _world_ray(start, end).is_empty()

func shoot(source: Fighter, head_only: bool) -> Dictionary:
	var weapon := source.weapon
	var origin := source.eye()
	var aim := Basis.from_euler(Vector3(source.pitch, source.yaw, 0.0))
	var spread := weapon.spread + source.bloom
	if source.ads:
		spread *= 0.72 if weapon.pellets > 1 else 0.25
	if source.crouched:
		spread *= 0.8
	if not source.is_on_floor():
		spread *= 1.65
	var ray := PhysicsRayQueryParameters3D.create(origin, origin, WORLD | HITBOXES)
	ray.exclude = [source.hits.get_rid()]
	ray.collide_with_areas = true
	ray.hit_from_inside = true
	var impacts := {}
	var end: Vector3
	var space := arena.get_world_3d().direct_space_state
	for i in weapon.pellets:
		var offset := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * spread
		var direction := aim * Vector3(offset.x, offset.y, -1.0).normalized()
		ray.to = origin + direction * weapon.distance
		var hit := space.intersect_ray(ray)
		if i == 0:
			end = hit.get("position", ray.to)
		if hit.is_empty() or not hit.collider is Area3D:
			continue
		var target := hit.collider.get_parent() as Fighter
		if target == null or target.team == source.team or target.status == "out":
			continue
		var owner_id := target.hits.shape_find_owner(hit.shape)
		var head := target.hits.shape_owner_get_owner(owner_id) == target.head
		if head_only and not head:
			continue
		# Resolve a volley once per target so spare pellets cannot finish a fresh knock.
		if not impacts.has(target.id):
			impacts[target.id] = {"damage": 0, "head": false, "pos": hit.position}
			end = hit.position
		var damage := weapon.damage
		if head:
			damage = roundi(damage * weapon.head_multiplier)
			impacts[target.id].head = true
			impacts[target.id].pos = hit.position
		impacts[target.id].damage += damage
	return {"end": end, "impacts": impacts}

func deploy(source: Fighter) -> bool:
	var basis := Basis(Vector3.UP, source.yaw)
	var anchor := source.position - basis.z * 2.35
	var floor_hit := _world_ray(anchor + Vector3.UP * 0.8, anchor + Vector3.DOWN * 2.0)
	if floor_hit.is_empty() or floor_hit.normal.y < 0.92:
		return false
	var floor_pos: Vector3 = floor_hit.position
	var center := floor_pos + Vector3.UP * (WALL_SIZE.y * 0.5 + 0.02)
	if not visible_between(source.eye(), center):
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = wall_shape
	query.transform = Transform3D(basis, center)
	query.collision_mask = WORLD | HULLS
	if not arena.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		return false
	var body := StaticBody3D.new()
	body.collision_layer = WORLD
	body.collision_mask = HULLS
	body.transform = query.transform
	var shape := CollisionShape3D.new()
	shape.shape = wall_shape
	body.add_child(shape)
	add_child(body)
	barriers.append({"pos": floor_pos, "yaw": source.yaw, "body": body, "life": 24.0})
	return true

func throw_grenade(source: Fighter) -> void:
	var aim := Basis.from_euler(Vector3(source.pitch, source.yaw, 0.0))
	projectiles.append({
		"id": source.id, "pos": source.eye(), "fuse": 2.2,
		"velocity": -aim.z * 14.0 + Vector3.UP * 4.8,
	})

func advance(delta: float) -> Array:
	for i in range(barriers.size() - 1, -1, -1):
		var wall: Dictionary = barriers[i]
		wall.life -= delta
		if wall.life <= 0.0:
			wall.body.queue_free()
			barriers.remove_at(i)
	var detonated := []
	for i in range(projectiles.size() - 1, -1, -1):
		var item: Dictionary = projectiles[i]
		if not item.velocity.is_zero_approx():
			item.velocity.y -= 16.0 * delta
			var next: Vector3 = item.pos + item.velocity * delta
			var hit := _world_ray(item.pos, next)
			if hit.is_empty():
				item.pos = next
			elif hit.normal.is_zero_approx():
				item.velocity = Vector3.ZERO
			else:
				item.pos = hit.position + hit.normal * 0.06
				item.velocity = item.velocity.bounce(hit.normal) * 0.46
				if item.velocity.length() < 0.75:
					item.velocity = Vector3.ZERO
		item.fuse -= delta
		if item.fuse <= 0.0:
			detonated.append(item)
			projectiles.remove_at(i)
	return detonated

func walls() -> Array:
	var result := []
	for wall in barriers:
		result.append({"pos": wall.pos, "yaw": wall.yaw})
	return result

func grenades() -> Array:
	var result := []
	for item in projectiles:
		result.append(item.pos)
	return result
