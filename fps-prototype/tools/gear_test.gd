extends Node3D

const Gear := preload("res://scripts/field_gear.gd")
const START := Vector3(12.5, 0.05, 20.0)

var failures := 0
var counts: Array[Vector2i] = []
var player: Player
var gear: Gear

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ", label)
		failures += 1
	else:
		print("ok ", label)

func _bot(arena: Node, point: Vector3) -> Bot:
	var bot := preload("res://scenes/bot.tscn").instantiate() as Bot
	bot.team = Combatant.TEAM_RED
	bot.position = point
	arena.add_child(bot)
	bot.set_physics_process(false)
	return bot

func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _ticks(2)
	Input.action_release(action)
	await _ticks(2)

func _barrier() -> Object:
	var origin := START + Vector3.UP
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.FORWARD * 4.0, 1 | 8)
	ray.collide_with_areas = true
	return get_world_3d().direct_space_state.intersect_ray(ray).get("collider")

func _ready() -> void:
	var game = preload("res://scenes/main.tscn").instantiate()
	game.auto_start = false
	add_child(game)
	player = game.player
	player.teleport(START, 0.0)
	gear = game.match_mgr.field_gear
	gear.changed.connect(func(g: int, w: int): counts.append(Vector2i(g, w)))
	gear.reset(0, 1)
	gear.add_charge(&"wall")
	gear.add_charge(&"grenade")
	check(counts.back() == Vector2i(1, 2) and game.hud._charges.text.contains("2"), "stock changes reach the HUD")
	await _ticks(3)
	await _tap(&"wall")
	gear.active = true
	player.frozen = true
	await _tap(&"grenade")
	check(gear.walls == 2 and gear.grenades == 1, "inactive or frozen players cannot use gear")
	player.frozen = false
	Input.action_press(&"grenade")
	await _ticks(2)
	player.dead = true
	await _ticks(2)
	Input.action_release(&"grenade")
	await _ticks(2)
	check(not gear._preview.visible and gear.grenades == 1, "death cancels a held throw")
	player.dead = false
	var red := _bot(self, START + Vector3.FORWARD * 2.25)
	await _ticks(3)
	await _tap(&"wall")
	check(gear.walls == 2, "occupied ground does not consume a wall")
	red.global_position = START + Vector3.FORWARD * 3.5
	await _ticks(2)
	await _tap(&"wall")
	var wall := _barrier()
	check(gear.walls == 1 and wall is Gear.IceWall, "instant wall blocks world + hitbox ray")
	await _tap(&"wall")
	check(gear.walls == 1, "overlapping placement rejected")
	gear._burst(START + Vector3.UP)
	check(red.hp() == red.max_health, "wall shields actors from pulse")
	if wall is Gear.IceWall:
		var hp := (wall as Gear.IceWall).hp
		await _tap(&"fire")
		check(wall.hp < hp and red.hp() == red.max_health and _barrier() == wall, "weapon damages wall instead of actor behind it")
		wall.damage_wall(300.0)
	await _ticks(2)
	check(_barrier() == red.hit_body, "breaking cover exposes hitbox")
	red.global_position = Vector3(12.5, 0, 10.5)
	var far := _bot(self, Vector3(12.5, 0, 12.6))
	Input.action_press(&"grenade")
	await _ticks(3)
	check(gear._preview.visible and gear._preview.multimesh.visible_instance_count > 1 and gear.grenades == 1, "hold previews the arc without spending")
	Input.action_release(&"grenade")
	await _ticks(3)
	check(not gear._preview.visible and gear._orbs.size() == 1 and gear.grenades == 0, "release spends once")
	gear.active = false
	await _ticks(Engine.physics_ticks_per_second * 2)
	check(gear._orbs.size() == 1 and red.hp() == red.max_health, "inactive rounds freeze the fuse")
	gear.active = true
	await _ticks(Engine.physics_ticks_per_second)
	check(not gear._orbs.is_empty() and gear._orbs.front().stuck and red.hp() == red.max_health, "landing waits for fuse")
	await _ticks(roundi(Engine.physics_ticks_per_second * 0.6))
	var other := SubViewport.new()
	other.own_world_3d = true
	add_child(other)
	var foreign := _bot(other, red.global_position)
	await _ticks(roundi(Engine.physics_ticks_per_second * 0.4))
	check(gear._orbs.is_empty() and red.hp() < far.hp() and far.hp() < far.max_health, "burst applies distance falloff")
	check(foreign.hp() == foreign.max_health, "other world is unaffected")
	other.queue_free()
	await _tap(&"grenade")
	check(gear._orbs.is_empty() and gear.grenades == 0, "exhausted stock stays empty")
	gear.reset(-1, -1)
	gear.add_charge(&"grenade")
	gear.add_charge(&"wall")
	await _tap(&"wall")
	await _tap(&"grenade")
	player.teleport(START + Vector3.LEFT * 6.0, 0.0)
	await _tap(&"wall")
	await _tap(&"grenade")
	check(gear._orbs.size() == 1 and gear.get_child_count() == 3, "unlimited gear has separate cooldowns")
	await _ticks(Engine.physics_ticks_per_second)
	await _tap(&"wall")
	await _tap(&"grenade")
	check(gear._orbs.size() == 2 and gear.get_child_count() == 5 and counts.back() == Vector2i(-1, -1), "unlimited gear recharges in one second")
	gear.reset(1, 2)
	await _ticks(2)
	check(gear._orbs.is_empty() and gear.get_child_count() == 1 and _barrier() == null, "round reset clears projectiles, effects and wall physics")
	get_tree().quit(1 if failures else 0)
