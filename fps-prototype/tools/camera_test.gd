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
	var hip := rig.position
	check(is_equal_approx(player.camera.fov, 90.0), "default hip field of view is 90 degrees")
	player._apply_look(Vector2(0.0, -10.0))
	player._process(0.05)
	check(is_equal_approx(rig.rotation.x, deg_to_rad(70.0)), "upward pitch stops at 70 degrees")
	player.teleport(Vector3.ZERO, 0.0)
	Input.action_press("free_look")
	player._apply_look(Vector2(1.0, 0.3))
	player._process(0.05)
	check(is_equal_approx(rig.rotation.y, -1.0) and is_zero_approx(player._yaw)
			and is_zero_approx(player.rotation.y), "free look orbits without steering or rotating the body")
	Input.action_release("free_look")
	player._process(0.05)
	check(rig.rotation.y > -1.0 and rig.rotation.y < -0.1, "release eases back to forward")
	player.teleport(Vector3.ZERO, 0.0)
	check(player.third_person and not weapons.visible and hip.x > 0.6 and hip.z > 1.6 and hip.z < 1.9,
			"both starts over the right shoulder in a match")
	weapons.ads_amount = 1.0
	player._process(0.2)
	check(player.third_person and rig.position.x > 0.4 and rig.position.z < hip.z - 0.4,
			"aim closes the gap without centering the operator")
	check(player.camera.fov > 60 and player.camera.fov < 65, "ADS eases toward 60 degrees")
	weapons.ads_amount = 0.0
	player.sprinting = true
	player._process(0.4)
	check(rig.position.z > hip.z + 0.2 and player.camera.fov > player.base_fov, "sprint opens peripheral view")
	player.sprinting = false
	player._process(0.4)
	await _press(&"shoulder")
	check(player.shoulder_side == -1.0 and rig.position.x < -0.5, "swap to left shoulder")
	await _press(&"view_toggle")
	check(not player.third_person and weapons.visible and rig.position.is_equal_approx(player.aim_point(true)), "return to eyes")
	player.configure_view()
	check(not player.third_person, "both remembers the selected view next round")
	await _press(&"view_toggle")
	check(player.third_person and rig.position.x > 0.5, "switch back to third person")
	for mode in [1, 2]:
		player.rules.camera_mode = mode
		player.configure_view()
		await _press(&"view_toggle")
		check(player.third_person == (mode == 2), "locked mode %s" % mode)

	weapons.set_loadout(Catalog.weapon(&"sniper"))
	Input.action_press("aim")
	weapons._process(0.2)
	player._process(0.2)
	check(not player.third_person and not weapons.visible and rig.position.is_equal_approx(player.aim_point(true)), "scope aligns at eyes")
	Input.action_release("aim")
	weapons._process(0.2)
	player._process(0.2)
	check(player.third_person and not weapons.visible and rig.position.x > 0.5, "scope returns to shoulder")

	var rear := _cover(Vector3(0, 1.5, 1.0), Vector3(3, 3, 0.2))
	await get_tree().physics_frame
	await get_tree().physics_frame
	player._process(0.2)
	check(rig.position.z > 0.4 and rig.position.z < 0.81, "sweep protects near plane")
	check(rig.position.x > 0.5, "rear obstruction keeps shoulder clear of reticle")
	var side := _cover(Vector3(0.65, 1.5, 0.5), Vector3(0.2, 3, 3))
	await get_tree().physics_frame
	await get_tree().physics_frame
	player._process(0.2)
	check(rig.position.x < 0.45 and rig.position.z < 0.81 and player.shoulder_blocked,
			"corner blocks lateral movement and keeps the model out of the reticle")
	side.queue_free()
	rear.queue_free()
	await get_tree().physics_frame
	player._process(1.0 / 60.0)
	check(rig.position.z > 0.8 and rig.position.z < hip.z - 0.2, "no snap outward after leaving cover")
	player._process(0.4)
	check(not player.shoulder_blocked and rig.position.distance_to(hip) < 0.02, "camera recovers its shoulder framing")

	# The center ray sees a narrow target that is occluded only from the player's eyes.
	var target := HitBox.new()
	target.actor = player
	target.collision_layer = 8
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.35, 0.35, 0.2)
	target.add_child(shape)
	target.position = rig.position + Vector3.FORWARD * 9.0
	add_child(target)
	player.rules.friendly_fire = true
	var near_wall := _cover(Vector3(0, 1.5, -1), Vector3(0.75, 3, 0.2))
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
	weapons.set_loadout(precise)
	weapons._shoot(precise)
	check(player.health < player.max_health, "clear shot converges on reticle")

	var ally: Bot = preload("res://scenes/bot.tscn").instantiate()
	ally.position = Vector3(6, 0, 0)
	ally.team = Combatant.TEAM_BLUE
	add_child(ally)
	ally.reset_physics_interpolation()
	player.dead = true
	player.spectate_target = ally
	player._process(0.2)
	check(ally.model.visible and not weapons.visible and rig.position.x > 6.5, "spectate from teammate shoulder")
	player.rules.camera_mode = 0
	player.configure_view()
	check(not ally.model.visible and rig.position.distance_to(ally.aim_point(true)) < 0.1, "both starts spectating at eyes")
	await get_tree().process_frame
	await _press(&"view_toggle")
	check(ally.model.visible and player.third_person, "spectator can still toggle shoulder view")
	player.rules.camera_mode = 1
	player.configure_view()
	check(not ally.model.visible and rig.position.distance_to(ally.aim_point(true)) < 0.1, "first-person spectator avoids clipping")
	player.reset_for_round(Vector3.ZERO, 0.0)
	check(ally.model.visible and weapons.visible and not player.third_person, "respawn restores models")

	await _movement()
	print("Camera checks: %d failures" % failures)
	get_tree().quit(int(failures > 0))

func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func _movement() -> void:
	var start := Vector3(40, 0, 0)
	_cover(start - Vector3.UP * 0.5, Vector3(20, 1, 30))
	player.rules.camera_mode = 0
	player.configure_view()
	player.teleport(start, 0.0)
	player.frozen = false
	player.set_physics_process(true)
	player.set_process(true)
	await _ticks(6)
	var capsule: CapsuleShape3D = player.get_node("CollisionShape3D").shape
	Input.action_press("move_right")
	await _ticks(3)
	check(player.velocity.x > 0 and player.velocity.x < player.walk_speed and player.rotation.y < 0
			and player.rotation.y > -1.5, "strafe builds speed and turns smoothly toward motion")
	await _ticks(25)
	check(absf(player.rotation.y + PI / 2) < 0.03 and is_zero_approx(player._yaw), "body turns independently of view")
	Input.action_press("aim")
	await _ticks(2)
	check(is_zero_approx(player.rotation.y), "ADS faces the camera heading")
	Input.action_release("aim")
	Input.action_release("move_right")
	await _ticks(3)
	check(player.velocity.x > 0 and player.velocity.x < player.walk_speed, "release brakes progressively")
	await _ticks(12)
	check(player.velocity.length() < 0.1, "inertia settles to rest")

	player.teleport(start, 0)
	Input.action_press("crouch")
	await _ticks(2)
	Input.action_release("crouch")
	await _ticks(14)
	check(player.stance == Player.Stance.CROUCH and is_equal_approx(capsule.height, 1.22)
			and player.camera_rig.position.y < 1.4, "crouch lowers capsule and camera")
	var ceiling := _cover(start + Vector3.UP * 1.5, Vector3(2, 0.15, 2))
	await _ticks(2)
	check(not player.set_stance(Player.Stance.STAND), "cannot stand inside a ceiling")
	ceiling.queue_free()
	await _ticks(2)
	Input.action_press("prone")
	await _ticks(2)
	Input.action_release("prone")
	Input.action_press("move_forward")
	await _ticks(12)
	check(player.stance == Player.Stance.PRONE and is_equal_approx(capsule.height, 0.8)
			and absf(player.velocity.z + Player.CONFIG.prone_speed) < 0.1
			and player.aim_point(true).y < 0.6, "prone lowers aim and movement speed")
	Input.action_release("move_forward")
	player._apply_look(Vector2(0, -5))
	await _ticks(10)
	check(player.camera.global_position.y > 0.09, "looking up from prone keeps the camera above ground")
	player._apply_look(Vector2(0, Player.MAX_PITCH))
	check(player.set_stance(Player.Stance.STAND), "stand again after clearance")
	Input.action_press("lean_left")
	await _ticks(15)
	check(player.lean_amount < -0.95 and player.aim_point(true).x < start.x - 0.25, "lean moves the sight origin")
	Input.action_release("lean_left")
	var side := _cover(start + Vector3(0.52, 1.5, 0), Vector3(0.2, 3.0, 2))
	Input.action_press("lean_right")
	await _ticks(26)
	check(player.lean_amount > 0 and player.aim_point(true).x < start.x + 0.30, "a wall limits the lean")
	Input.action_release("lean_right")
	side.queue_free()
	player.teleport(start, 0.0)
	var hurdle := _cover(start + Vector3(0, 0.39, -1.4), Vector3(3, 0.78, 0.37))
	await _ticks(4)
	Input.action_press("move_forward")
	var peak := 0.0
	for i in 58:
		await _ticks(1)
		peak = maxf(peak, player.global_position.y)
	check(peak > 0.78 and player.position.z < -2.0 and player.is_on_floor(), "forward motion vaults a low hurdle")
	player.teleport(start, 0.0)
	hurdle.position.y = 0.90
	await _ticks(40)
	check(player.position.z > -1.0 and player.position.y < 0.05, "high cover blocks auto-vault")
	Input.action_release("move_forward")
