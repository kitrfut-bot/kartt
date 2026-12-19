extends Node3D

var failures := 0
var player: Player

func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		printerr("FAIL ", label)
	else:
		print("ok ", label)

func _press(action: StringName) -> void:
	Input.action_press(action)
	player._process(0.2)
	Input.action_release(action)
	await get_tree().process_frame

func _cover(center: Vector3, size: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	wall.add_child(shape)
	wall.position = center
	add_child(wall)
	return wall

func _ready() -> void:
	player = preload("res://scenes/player.tscn").instantiate()
	player.in_match = true
	add_child(player)
	player.set_process(false)
	player.set_physics_process(false)
	var weapons := player.weapons
	weapons.set_process(false)
	var rig := player.camera_rig
	await get_tree().process_frame
	var hip := rig.global_position
	check(is_equal_approx(player.camera.fov, 90.0), "default hip FOV")
	check(player.third_person and not weapons.visible and is_zero_approx(hip.x) and hip.y > player.eye_height + 0.35 and hip.z > 1.6 and hip.z < 1.9,
			"match starts centered behind the operator with the reticle above their head")
	_check_rotation()
	weapons.ads_amount = 1.0
	player._process(0.2)
	check(player.third_person and is_zero_approx(rig.global_position.x) and rig.global_position.z < hip.z - 0.4,
			"aim stays centered while moving closer")
	check(player.camera.fov > 60.0 and player.camera.fov < 65.0, "ADS eases toward 60 degrees")
	weapons.ads_amount = 0.0
	player.sprinting = true
	player._process(0.4)
	check(rig.global_position.z > hip.z + 0.2 and player.camera.fov > player.base_fov, "sprint opens peripheral view")
	player.sprinting = false
	player._process(0.4)
	await _press(&"view_toggle")
	check(not player.third_person and weapons.visible and rig.global_position.is_equal_approx(player.aim_point(true)), "return to eyes")
	player.configure_view()
	check(not player.third_person, "both remembers the selected view next round")
	await _press(&"view_toggle")
	check(player.third_person and is_zero_approx(rig.global_position.x), "switch back to third person")
	for mode in [1, 2]:
		player.rules.camera_mode = mode
		player.configure_view()
		await _press(&"view_toggle")
		check(player.third_person == (mode == 2), "locked mode %s" % mode)

	weapons.set_loadout(Catalog.weapon(&"sniper"))
	Input.action_press("aim")
	weapons._process(0.2)
	player._process(0.2)
	check(not player.third_person and not weapons.visible and rig.global_position.is_equal_approx(player.aim_point(true)), "scope aligns at eyes")
	Input.action_release("aim")
	weapons._process(0.2)
	player._process(0.2)
	check(player.third_person and not weapons.visible and is_zero_approx(rig.global_position.x), "scope returns to centered third person")

	var rear := _cover(Vector3(0, 1.5, 1.0), Vector3(3, 3, 0.2))
	await get_tree().physics_frame
	await get_tree().physics_frame
	player._process(0.2)
	check(rig.global_position.z > 0.4 and rig.global_position.z < 0.81, "sweep protects near plane")
	check(is_zero_approx(rig.global_position.x), "rear obstruction keeps view centered")
	var ceiling := _cover(Vector3(0, 1.98, 0.5), Vector3(3, 0.2, 3))
	await get_tree().physics_frame
	await get_tree().physics_frame
	player._process(0.2)
	check(is_zero_approx(rig.global_position.x) and rig.global_position.y < 1.88 and player.camera_blocked,
			"low ceiling retracts the camera and hides the obstructing model")
	ceiling.queue_free()
	rear.queue_free()
	await get_tree().physics_frame
	player._process(1.0 / 60.0)
	check(rig.global_position.z > 0.8 and rig.global_position.z < hip.z - 0.2, "no snap outward after leaving cover")
	player._process(0.4)
	check(not player.camera_blocked and rig.global_position.distance_to(hip) < 0.02, "camera recovers its centered framing")

	# The center ray sees a narrow target that is occluded only from the player's eyes.
	var target := HitBox.new()
	target.actor = player
	target.collision_layer = 8
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.35, 0.35, 0.2)
	target.add_child(shape)
	target.position = rig.global_position + Vector3.FORWARD * 9.0
	add_child(target)
	player.rules.friendly_fire = true
	var near_wall := _cover(Vector3(0, 0.95, -1), Vector3(0.75, 1.9, 0.2))
	var precise: WeaponData = weapons.pistol.duplicate()
	precise.air_spread = 0.0
	precise.base_spread = 0.0
	weapons.set_loadout(precise)
	await get_tree().physics_frame
	await get_tree().physics_frame
	weapons._shoot(precise)
	check(player.health == player.max_health, "camera cannot shoot around cover")
	near_wall.queue_free()
	await get_tree().physics_frame
	var muzzle := Vector3(-0.85, 1.4, -0.44)
	weapons.third_person_muzzle = func(): return muzzle
	var muzzle_wall := _cover(Vector3(-0.64, 1.44, -1.4), Vector3(0.34, 0.6, 0.2))
	await get_tree().physics_frame
	await get_tree().physics_frame
	weapons.set_loadout(precise)
	weapons._shoot(precise)
	check(player.health == player.max_health, "cover blocking only the muzzle stops a centered shot")
	muzzle_wall.queue_free()
	await get_tree().physics_frame
	weapons.set_loadout(precise)
	weapons._shoot(precise)
	check(player.health < player.max_health, "clear shot converges on reticle")
	weapons.third_person_muzzle = Callable()

	var ally: Bot = preload("res://scenes/bot.tscn").instantiate()
	ally.position = Vector3(6, 0, 0)
	ally.team = Combatant.TEAM_BLUE
	add_child(ally)
	ally.reset_physics_interpolation()
	player.dead = true
	player.spectate_target = ally
	player._process(0.2)
	check(ally.model.visible and not weapons.visible and is_equal_approx(rig.global_position.x, ally.position.x), "spectate behind teammate")
	player.rules.camera_mode = 0
	player.configure_view()
	check(not ally.model.visible and rig.global_position.distance_to(ally.aim_point(true)) < 0.1, "both starts spectating at eyes")
	await get_tree().process_frame
	await _press(&"view_toggle")
	check(ally.model.visible and player.third_person, "spectator can still toggle centered view")
	player.rules.camera_mode = 1
	player.configure_view()
	check(not ally.model.visible and rig.global_position.distance_to(ally.aim_point(true)) < 0.1, "first-person spectator avoids clipping")
	player.reset_for_round(Vector3.ZERO, 0.0)
	check(ally.model.visible and weapons.visible and not player.third_person, "respawn restores models")

	await _movement_checks()
	print("Camera checks: %d failures" % failures)
	get_tree().quit(int(failures > 0))

func _check_rotation() -> void:
	var origin := player.global_position
	var body := player.rotation.y
	player.add_punch(2.0, 0.5)
	player._apply_look(Vector2(0.6, -0.35))
	player._process(1.0 / 60.0)
	var yaw := -0.6 + deg_to_rad(0.5)
	var pitch := 0.35 + deg_to_rad(2.0)
	check(is_equal_approx(player.yaw_pivot.rotation.y, yaw) and is_equal_approx(player.pitch_pivot.rotation.x, pitch),
			"swipe and kick add on separate axes in one frame")
	for i in 60:
		player._process(1.0 / 60.0)
	check(absf(player.camera.global_rotation.x - 0.35) < 0.001 and absf(player.camera.global_rotation.y + 0.6) < 0.001,
			"recoil recovery preserves the new swipe angle")
	player.add_trauma(1.0)
	for i in 32:
		player._apply_look(Vector2(0.44, -0.13 if i < 12 else 0.17))
		player._process(1.0 / 120.0)
		if absf(player.camera.global_basis.x.y) > 0.00001:
			check(false, "no roll across full orbits and both pitch limits")
			break
	check(player.global_position == origin and player.rotation.y == body, "orbit cannot translate or spin idle body")
	player.trauma = 0.0
	player.teleport(origin, body)
	player.invert_y = true
	player._apply_look(Vector2(0, -0.4))
	check(is_equal_approx(player._pitch, -0.4), "inverted swipe uses the opposite pitch sign")
	player.invert_y = false
	player.teleport(origin, body)

func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
		player._physics_process(1.0 / 60.0)
		player._process(1.0 / 60.0)

func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _ticks(1)
	Input.action_release(action)
	await _ticks(1)

func _movement_checks() -> void:
	var start := Vector3(20, 0, 0)
	_cover(start + Vector3.DOWN * 0.5, Vector3(20, 1, 20))
	player.rules.camera_mode = 2
	player.configure_view()
	player.teleport(start, 0.0)
	player.frozen = false
	await _ticks(4)
	var base_spread := player.weapons.current_spread()
	Input.action_press("free_look")
	player._apply_look(Vector2(1.0, -0.3))
	Input.action_press("move_forward")
	await _ticks(1)
	check(player.velocity.z < 0 and -player.velocity.z < player.walk_speed, "accelerates from rest")
	await _ticks(10)
	check(is_zero_approx(player.rotation.y) and is_zero_approx(player.velocity.x)
			and player.camera_rig.global_rotation.y < -0.9, "orbit leaves travel and body heading alone")
	check(player.weapons.current_spread() > base_spread, "movement widens spread")
	Input.action_release("free_look")
	Input.action_release("move_forward")
	await _ticks(1)
	check(player.velocity.z < 0 and -player.velocity.z < player.walk_speed, "coasts after release")
	await _ticks(20)
	check(absf(player.camera_rig.global_rotation.y) < 0.01 and player.velocity.is_zero_approx(), "orbit and movement settle")
	Input.action_press("move_right")
	await _ticks(2)
	check(player.rotation.y < -0.1 and player.rotation.y > -PI / 2, "turns gradually toward travel")
	Input.action_press("aim")
	await _ticks(1)
	check(is_equal_approx(player.rotation.y, player.camera_rig.global_rotation.y), "ADS faces camera while strafing")
	Input.action_release("aim")
	Input.action_release("move_right")
	player.add_punch(2.0, 0.0)
	await _ticks(1)
	check(player.camera_rig.global_rotation.x > 0.03, "recoil kicks the camera upward")
	player.teleport(start, 0.0)
	await _tap(&"crouch")
	var shape := player.get_node("CollisionShape3D") as CollisionShape3D
	var crouch_height: float = shape.shape.height
	check(crouch_height < 1.8 and is_equal_approx(shape.position.y, crouch_height / 2)
			and player.aim_point(true).y < 1.3, "crouch lowers the eyes and capsule without moving the feet")
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _ticks(12)
	check(not player.sprinting and is_equal_approx(-player.velocity.z, player.crouch_speed), "crouch limits sprint")
	await _tap(&"prone")
	await _ticks(8)
	check(shape.shape.height < crouch_height and player.aim_point(true).y < 0.8
			and is_equal_approx(-player.velocity.z, player.prone_speed), "prone lowers the capsule, eye and speed")
	Input.action_release("move_forward")
	Input.action_release("sprint")
	var roof := _cover(player.position + Vector3.UP, Vector3(3, 0.2, 3))
	await _ticks(2)
	await _tap(&"prone")
	check(player.stance == Player.Stance.PRONE, "cannot stand under a low ceiling")
	roof.queue_free()
	await _ticks(2)
	await _tap(&"prone")
	check(player.stance == Player.Stance.STAND and is_equal_approx(shape.shape.height, 1.8), "stand in open space")
	Input.action_press("lean_left")
	await _ticks(12)
	check(player.aim_point(true).x < start.x - 0.3 and is_zero_approx(player.camera.global_rotation.z), "lean shifts view without roll")
	Input.action_release("lean_left")
	player.teleport(start, 0.0)
	player._apply_look(Vector2(0, -2))
	await _ticks(2)
	check(player.camera.global_position.y > 0.08, "upward look keeps camera above ground")
	player.teleport(start, 0.0)
	var barrier := _cover(start + Vector3(0, 0.4, -1.6), Vector3(3, 0.8, 0.3))
	await _ticks(2)
	Input.action_press("move_forward")
	await _ticks(55)
	check(player.position.z < -2.1 and player.is_on_floor(), "forward travel vaults low cover without jump input")
	barrier.position.y = 0.9
	barrier.get_child(0).shape.size.y = 1.8
	player.teleport(start, 0.0)
	await _ticks(36)
	check(player.position.z > -1.2 and player.is_on_floor(), "tall cover blocks automatic vaults")
	Input.action_release("move_forward")
