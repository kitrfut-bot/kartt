class_name FieldGear
extends Node3D
## Round-local, cosmetic and gameplay geometry share the arena's World3D.

signal thrown
signal changed(grenades: int, walls: int)

const WORLD := 1
const ACTORS := 2 | 4
const WALL_SIZE := Vector3(3.6, 2.35, 0.48)
const FUSE := 1.8
const RADIUS := 5.0
const DOTS := 54

static var _ice_mesh: ArrayMesh

class IceWall extends StaticBody3D:
	const MAX_HP := 260.0
	var hp := MAX_HP
	var ice := StandardMaterial3D.new()

	func damage_wall(amount: float) -> void:
		if hp <= 0.0 or amount <= 0.0:
			return
		hp -= amount
		ice.albedo_color = Color("435e96").lerp(Color.WHITE, maxf(0.0, hp / MAX_HP))
		if hp <= 0.0:
			collision_layer = 0
			get_parent()._pulse(global_position, Color("a6fbff"), 2.2)
			queue_free()

class Orb extends MeshInstance3D:
	var start: Vector3
	var travel: Vector3
	var age := 0.0
	var stuck := false

	static func sample(origin: Vector3, velocity: Vector3, t: float) -> Vector3:
		return origin + velocity * t + Vector3.DOWN * (10.0 * t * t)

var grenades := 0
var walls := 0
var active := false:
	set(value):
		active = value
		if not active and _preview:
			_preview.hide()

var _player: Player
var _preview: MultiMeshInstance3D
var _orbs: Array[Orb] = []
var _grenade_wait := 0.0
var _wall_wait := 0.0

func setup(player: Player) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_player = player
	_preview = MultiMeshInstance3D.new()
	_preview.name = "Arc"
	_preview.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview.multimesh = MultiMesh.new()
	_preview.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_preview.multimesh.mesh = _bead(Color("ffdf6b"))
	_preview.multimesh.instance_count = DOTS
	_preview.hide()
	add_child(_preview)

func reset(count: int, barriers: int) -> void:
	grenades = count
	walls = barriers
	_grenade_wait = 0.0
	_wall_wait = 0.0
	_orbs.clear()
	_preview.hide()
	for child in get_children():
		if child != _preview:
			remove_child(child)
			child.queue_free()
	changed.emit(grenades, walls)

func add_charge(item: StringName) -> void:
	if item == &"grenade" and grenades >= 0:
		grenades += 1
	elif item == &"wall" and walls >= 0:
		walls += 1
	else:
		return
	changed.emit(grenades, walls)

func _physics_process(delta: float) -> void:
	if not active:
		return
	for i in range(_orbs.size() - 1, -1, -1):
		_advance(_orbs[i], delta)
	_grenade_wait = move_toward(_grenade_wait, 0.0, delta)
	_wall_wait = move_toward(_wall_wait, 0.0, delta)
	if _player.frozen or not _player.is_standing() or is_instance_valid(_player.revive_target):
		_preview.hide()
		return
	if Input.is_action_just_pressed(&"wall"):
		if walls != 0 and _wall_wait == 0.0 and _deploy_wall():
			if walls < 0:
				_wall_wait = 1.0
			else:
				walls -= 1
			changed.emit(grenades, walls)
		else:
			SFX.play(&"denied")
	if grenades != 0 and _grenade_wait == 0.0:
		if Input.is_action_pressed(&"grenade"):
			_draw_arc()
		elif _preview.visible or Input.is_action_just_pressed(&"grenade"):
			_throw()
	elif Input.is_action_just_pressed(&"grenade"):
		SFX.play(&"denied")

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(a, b, WORLD)
	return get_world_3d().direct_space_state.intersect_ray(query)

func _travel() -> Vector3:
	return -_player.camera_rig.global_basis.z * 13.0 + Vector3.UP * 7.0

func _draw_arc() -> void:
	var start := _player.aim_point(true)
	var travel := _travel()
	var point := start
	for i in DOTS:
		var end := Orb.sample(start, travel, FUSE * (i + 1) / DOTS)
		var hit := _ray(point, end)
		point = hit.position + hit.normal * 0.12 if hit else end
		var last := not hit.is_empty() or i == DOTS - 1
		var size := minf(0.16 if last else 0.05, start.distance_to(point) * 0.009)
		_preview.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), to_local(point)))
		if last:
			_preview.multimesh.visible_instance_count = i + 1
			break
	_preview.show()

func _throw() -> void:
	thrown.emit()
	_preview.hide()
	var orb := Orb.new()
	orb.start = _player.aim_point(true)
	orb.travel = _travel()
	orb.mesh = _bead(Color("ff973e"))
	orb.hide()
	add_child(orb)
	orb.global_position = orb.start
	orb.reset_physics_interpolation()
	_orbs.append(orb)
	if grenades < 0:
		_grenade_wait = 1.0
	else:
		grenades -= 1
	changed.emit(grenades, walls)

func _advance(orb: Orb, delta: float) -> void:
	orb.age = minf(FUSE, orb.age + delta)
	if not orb.stuck:
		var end := Orb.sample(orb.start, orb.travel, orb.age)
		var hit := _ray(orb.global_position, end)
		orb.stuck = not hit.is_empty()
		orb.global_position = hit.position + hit.normal * 0.12 if hit else end
	var size := 0.12 + 0.025 * sin(orb.age * 22.0)
	orb.scale = Vector3.ONE * size
	orb.show()
	if orb.age >= FUSE:
		_orbs.erase(orb)
		orb.queue_free()
		_burst(orb.global_position)

func _burst(center: Vector3) -> void:
	SFX.play_3d(&"grenade", center, -3.0)
	_pulse(center, Color("ffb441"), RADIUS)
	var confirmed := false
	var killed := false
	for member in _player.world_nodes(&"combatants"):
		var actor := member as Combatant
		if not actor or not actor.is_alive():
			continue
		var point := actor.global_position + Vector3.UP
		var weight := 1.0 - center.distance_to(point) / RADIUS
		if weight <= 0.0 or not _ray(center, point).is_empty():
			continue
		var result := actor.take_damage(135.0 * weight, center, false, _player, &"grenade")
		if not result.is_empty():
			confirmed = true
			killed = killed or result.get("killed", false)
	if confirmed:
		_player.weapons.hit_confirmed.emit(killed, false)
	# Evaluate cover before breaking it, so every actor sees the same shield.
	for child in get_children():
		if child is IceWall:
			var weight := 1.0 - center.distance_to(child.global_position) / RADIUS
			if weight > 0.0 and _ray(center, child.global_position).get("collider") == child:
				child.damage_wall(185.0 * weight)

func _deploy_wall() -> bool:
	var view := _player.camera_rig.global_transform
	view.origin = _player.aim_point(true)
	var forward := -view.basis.z
	var flat := Vector3(forward.x, 0, forward.z).normalized()
	var reach := 2.25  # Level view places cover just ahead; look down to aim at a spot.
	if forward.y < -0.2:
		reach = clampf(_player.eye_height * forward.dot(flat) / -forward.y, 1.2, 5.0)
	var anchor := view.origin + flat * reach
	var ground := _ray(anchor, anchor + Vector3.DOWN * 4.0)
	if not ground or ground.normal.y < 0.98:
		return false
	var base: Vector3 = ground.position
	if _ray(view.origin, base + Vector3.UP * 0.1):
		return false
	var axes := Basis.looking_at(flat)
	for side in [-1.0, 1.0]:
		var edge: Vector3 = base + axes.x * side * (WALL_SIZE.x * 0.48)
		if not _ray(edge + Vector3.UP * 0.08, edge - Vector3.UP * 0.08):
			return false
	var shape := BoxShape3D.new()
	shape.size = WALL_SIZE
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(axes, base + Vector3.UP * (WALL_SIZE.y * 0.5 + 0.025))
	query.collision_mask = WORLD | ACTORS
	if get_world_3d().direct_space_state.intersect_shape(query, 1):
		return false
	var wall := IceWall.new()
	wall.name = "GlooWall"
	wall.collision_layer = WORLD
	wall.collision_mask = 0
	var solid := CollisionShape3D.new()
	solid.shape = shape
	wall.add_child(solid)
	add_child(wall)
	wall.global_transform = Transform3D(axes, base + Vector3.UP * WALL_SIZE.y * 0.5)
	wall.reset_physics_interpolation()
	_build_ice(wall)
	SFX.play_3d(&"wall", base, -4.0)
	return true

func _build_ice(wall: IceWall) -> void:
	# Bake the shell once. Only the damage tint varies between walls.
	if not _ice_mesh:
		var art := preload("res://scripts/viewmodel_mesh.gd").new()
		art.block(-180, 180, -117.5, 117.5, 28, Color("286d94"), 2)
		for i in range(-3, 4):
			var x := i * 51.0
			art.block(x - 25, x + 25, -117.5, 117.5, 42, Color("b2f4ff"), 6)
			art.block(x - 24, x + 24, -116, 103 - absi(i) * 4, 46, Color("57c8e5"), 5)
			art.block(x - 17, x + 17, -109, -53 + absi(i) * 6, 48, Color("3182ac"), 3)
		_ice_mesh = art.bake()
	wall.ice.vertex_color_use_as_albedo = true
	wall.ice.roughness = 0.32
	var shell := MeshInstance3D.new()
	shell.mesh = _ice_mesh
	shell.material_override = wall.ice
	shell.rotation.y = PI * 0.5
	wall.add_child(shell)

func _bead(tint: Color) -> SphereMesh:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = tint
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	mesh.material = material
	return mesh

func _pulse(center: Vector3, tint: Color, radius: float) -> void:
	var flash := MeshInstance3D.new()
	flash.mesh = _bead(tint)
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := flash.mesh.material as StandardMaterial3D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	add_child(flash)
	flash.global_position = center
	flash.scale = Vector3.ONE * 0.25
	flash.reset_physics_interpolation()
	var tween := flash.create_tween().set_parallel()
	tween.tween_property(flash, "scale", Vector3.ONE * radius, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.28)
	tween.chain().tween_callback(flash.queue_free)
