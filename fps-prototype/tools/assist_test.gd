extends Node3D

var failures := 0

func check(value: bool, label: String) -> void:
	if not value:
		printerr("FAIL ", label)
		failures += 1
	else:
		print("ok ", label)

func _ready() -> void:
	var assist := preload("res://scripts/aim_help.gd").new()
	var player: Player = preload("res://scenes/player.tscn").instantiate()
	var bot: Bot = preload("res://scenes/bot.tscn").instantiate()
	bot.team = 1
	add_child(player)
	add_child(bot)
	player.set_physics_process(false)
	player.set_process(false)
	player.frozen = false
	player.camera_rig.global_transform = Transform3D(Basis.IDENTITY, Vector3.UP * 1.62)
	bot.position = Vector3(0.15, 0, -12)
	var delta := Vector2(0.003, 0.0)
	player.rules.aim_assist = 0
	check(assist.adjust(player, delta) == delta, "off leaves look unchanged")
	player.rules.aim_assist = 1
	var low := assist.adjust(player, delta)
	check(low.x < delta.x and low.y > 0.0, "low slows and pulls toward torso")
	player.rules.aim_assist = 2
	var high := assist.adjust(player, delta)
	check(high.x < low.x and high.y > low.y, "high increases slowdown and pull without head snap")
	player.rules.aim_assist = 3
	var snap := assist.adjust(player, delta)
	check(is_equal_approx(snap.x, atan2(0.15, 12)) and is_zero_approx(snap.y), "very high only snaps within head cone")
	player.touch_look(delta)
	check(is_equal_approx(player._yaw, -snap.x), "touch path uses the configured assist")
	player._yaw = 0.0
	player._apply_look(delta)
	check(is_equal_approx(player._yaw, -delta.x), "mouse look stays raw")
	player._yaw = 0.0
	Input.action_press(&"look_right", 0.4)
	player._process(1.0 / 60.0)
	Input.action_release(&"look_right")
	check(is_equal_approx(player._yaw, -snap.x), "right stick follows the same assist rule")
	player._yaw = 0.0
	player._update_camera(0.0)
	check(assist.adjust(player, Vector2.ZERO).is_zero_approx(), "no input never moves view")
	bot.position.x = 0.65
	check(assist.adjust(player, delta).y > 0.0, "no head snap outside narrow cone")
	bot.team = 0
	check(assist.adjust(player, delta) == delta, "friendly ignored")
	bot.team = 1
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(5, 4, 1)
	wall.add_child(shape)
	add_child(wall)
	wall.position = Vector3(0, 1, -5)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(assist.adjust(player, delta) == delta, "occluded enemy ignored")
	get_tree().quit(int(failures > 0))
