extends Node

var failures := 0
var arena: String

func check(ok: bool, message: String) -> void:
	if ok:
		print("ok ", arena, ": ", message)
	else:
		printerr("FAIL ", arena, ": ", message)
		failures += 1

func _ready() -> void:
	var capture := OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name() != "headless"
	for i in 2:
		Settings.practice.map_id = i
		arena = PracticeRules.ARENAS[i]
		var game := preload("res://scenes/main.tscn").instantiate()
		add_child(game)
		for tick in 4:
			await get_tree().physics_frame
		# The region bakes synchronously, but the navigation map syncs on a worker.
		var nav: RID = game.level.get_world_3d().navigation_map
		for tick in 90:
			if NavigationServer3D.map_get_iteration_id(nav) > 0 and NavigationServer3D.map_get_closest_point_owner(nav, game.level.blue_spawns[0]) == game.level.nav_region.get_rid():
				break
			await get_tree().physics_frame
		_geometry(game.level, i)
		check(game.bots_root.get_child_count() == 7, "4v4 practice roster")
		var starts := {}
		for bot: Bot in game.bots_root.get_children():
			starts[bot] = bot.global_position
		game.match_mgr.ready_up()
		for tick in (16 if capture else 100):
			await get_tree().physics_frame
		var moved := [0, 0]
		for bot: Bot in game.bots_root.get_children():
			var offset: Vector3 = bot.global_position - starts[bot]
			if Vector2(offset.x, offset.z).length() > (0.08 if capture else 1.0):
				moved[bot.team] += 1
		check(moved[0] > 0 and moved[1] > 0, "both squads move from spawn")
		if capture and i == 1:
			DirAccess.make_dir_recursive_absolute("/tmp/verify")
			await _shot("foundry_play")
			game.hud.hide()
			var camera := Camera3D.new()
			game.add_child(camera)
			camera.look_at_from_position(Vector3(-5, 4.5, 19), Vector3(2, 3, 0))
			camera.make_current()
			await _shot("foundry")
		game.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	if capture:
		for voice in SFX.get_children():
			if voice is AudioStreamPlayer or voice is AudioStreamPlayer3D:
				voice.stop()
		await get_tree().create_timer(0.15, true).timeout
	get_tree().quit(int(failures > 0))

func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "/tmp/verify/%s.png" % label
	check(get_viewport().get_texture().get_image().save_png(path) == OK, "captured " + label)

func _geometry(level: Level, id: int) -> void:
	var world := level.get_world_3d()
	var space := world.direct_space_state
	var nav := world.navigation_map
	var start := level.blue_spawns[0]
	var spawns := level.blue_spawns + level.red_spawns
	check(level.blue_spawns.size() == 4 and level.red_spawns.size() == 4, "four spawns per side")
	var shape := PhysicsShapeQueryParameters3D.new()
	shape.collision_mask = 1
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	var clear := true
	var reachable := true
	for pos in spawns:
		shape.transform = Transform3D(Basis.IDENTITY, pos + Vector3.UP * 0.9)
		var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos, pos + Vector3.DOWN, 1))
		clear = clear and not floor_hit.is_empty() and space.intersect_shape(shape).is_empty() and spawns.count(pos) == 1
		reachable = reachable and _connected(nav, start, pos)
	check(clear, "distinct unobstructed spawns on solid ground")
	check(reachable, "navigation connects all spawns")
	var markers := get_tree().get_nodes_in_group("waypoints")
	reachable = true
	for point: Marker3D in markers:
		if not _connected(nav, start, point.global_position):
			printerr("Unreachable marker: ", point.global_position)
			reachable = false
	check(markers.size() == (10 if id == 0 else 15) and reachable, "patrol markers reachable")
	var metal := 0
	var cover := 0
	for b: Array in level.BLOCKS:
		if b[3] != &"platform" and b[3] != &"cover":
			continue
		var p: Vector3 = b[0]
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 4, p + Vector3.DOWN, 1))
		if hit.is_empty():
			continue
		if b[3] == &"cover" and hit.position.y >= 1.0:
			cover += 1
		if b[3] == &"platform" and hit.position.y > 0.5 and hit.collider.get_meta(&"surface", &"") == &"metal" and _connected(nav, start, hit.position):
			metal += 1
	check(cover >= 8, "solid cover")
	check(metal == (3 if id == 0 else 6), "raised metal decks and ramps are walkable and connected")

func _connected(nav: RID, start: Vector3, goal: Vector3) -> bool:
	var path := NavigationServer3D.map_get_path(nav, start, goal, true)
	if path.is_empty():
		return false
	var endpoint := path[-1]
	return endpoint.distance_to(goal) < 0.65 and endpoint.distance_to(NavigationServer3D.map_get_closest_point(nav, goal)) < 0.05
