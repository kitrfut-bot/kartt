extends Node

var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ", label)
		failures += 1
	else:
		print("ok ", label)

func _arena():
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	add_child(viewport)
	var game = preload("res://scenes/main.tscn").instantiate()
	viewport.add_child(game)
	return game

func _ready() -> void:
	Settings.practice.blue_size = 2
	Settings.practice.red_size = 1
	var a = _arena()
	var b = _arena()
	var red_a: Bot = a.bots_root.get_child(1)
	var red_b: Bot = b.bots_root.get_child(1)
	var blue_a: Bot = a.bots_root.get_child(0)
	var blue_b: Bot = b.bots_root.get_child(0)

	# Freeze both squads in the buy phase, above cover. B's player is closer to A's red bot.
	var origin := Vector3(0, 50, 0)
	red_a.global_position = origin
	red_b.global_position = origin + Vector3.RIGHT * 0.7
	red_a.rotation.y = 0
	red_b.rotation.y = 0
	blue_a.global_position = origin + Vector3.BACK * 10
	blue_b.global_position = blue_a.global_position
	a.player.global_position = origin + Vector3.FORWARD * 8
	b.player.global_position = red_b.global_position + Vector3.FORWARD * 2
	for tick in 3:
		await get_tree().physics_frame

	var world_a := red_a.get_world_3d()
	var world_b := red_b.get_world_3d()
	check(world_a.space != world_b.space and world_a.navigation_map != world_b.navigation_map, "separate physics and navigation spaces")
	var start := red_b.global_position + Vector3.UP
	var ray := PhysicsRayQueryParameters3D.create(start, start + Vector3.FORWARD * 3, 2)
	check(world_b.direct_space_state.intersect_ray(ray).get("collider") == b.player and world_a.direct_space_state.intersect_ray(ray).is_empty(), "only B's physics query hits B's player")

	red_a._sense()
	red_b._sense()
	check(red_a.target == a.player and red_b.target == b.player, "closer player in another world cannot draw aggro")
	check(red_a._separation().is_zero_approx(), "no repulsion from adjacent foreign bot")
	blue_a.global_position = origin + Vector3.LEFT * 0.7
	check(red_a._separation().x > 0, "adjacent local bot produces separation")
	blue_a.global_position = origin + Vector3.BACK * 10

	var local_goal := origin + Vector3.FORWARD * 30
	for point in get_tree().get_nodes_in_group("waypoints"):
		point.global_position = local_goal if a.level.is_ancestor_of(point) else origin + Vector3.FORWARD * 9
	red_a._pick_waypoint()
	check(red_a._has_waypoint and red_a._waypoint == local_goal, "hunt ignores closer foreign waypoints")

	a.player.weapons.shot_fired.emit(a.player.global_position, 28.0)
	red_a._apply_pending_state()
	red_b._apply_pending_state()
	check(red_a.state == Bot.State.ALERT and red_b.state == Bot.State.SEARCH, "player gunfire alerts only local enemies")
	red_a._fire()
	blue_a._apply_pending_state()
	blue_b._apply_pending_state()
	check(blue_a.state == Bot.State.ALERT and blue_b.state == Bot.State.SEARCH, "bot gunfire alerts only local enemies")
	var before := red_a.hp()
	red_a.take_damage(10.0, origin, false, b.player)
	check(red_a.hp() == before and red_a.target == a.player, "foreign attacker cannot damage or redirect a bot")
	get_tree().quit(int(failures > 0))
