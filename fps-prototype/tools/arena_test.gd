extends Node

var failures := 0

func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
	print("ok " if value else "FAIL ", label)

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	var arena := preload("res://server/arena.gd").new()
	add_child(arena)
	var rules := PracticeRules.new()
	rules.map_id = 1
	rules.blue_size = 2
	rules.red_size = 2
	arena.setup(rules, true, [
		{"name":"Alpha", "id":9, "team":0}, {"name":"Echo", "id":12, "team":1}, {"name":"Iris", "id":13, "team":1}])
	await frames(4)
	var a: Player = arena._actors[0]
	var b: Player = arena._actors[4]
	check(arena.level.map_id == 1 and arena.state().actors.size() == 4, "Foundry room fills empty slots with bots")
	arena.accept_frame(12, {"buy":"armor"})
	arena.accept_frame(9, {"buy":"rifle"})
	arena.accept_frame(9, {"buy":"armor"})
	check(a.weapons.current().id == &"rifle" and a.armor == 0 and b.armor == Catalog.ARMOR_POINTS, "authority checks purchases per peer")
	arena.accept_frame(9, {"ready":true})
	check(arena.sim.phase == RoundSimulation.Phase.BUY, "ready waits for both peers")
	arena.accept_frame(12, {"ready":true})
	arena.accept_frame(13, {"ready":true})
	arena._actors[1].set_physics_process(false)
	a.teleport(Vector3(3, 0.1, 20), 0)
	b.teleport(Vector3(3, 0.1, 16), PI)
	await frames(8)
	arena.accept_frame(9, {"damage":999, "hp":1, "x":0, "p":[0,0,0], "buy":"armor"})
	await frames(3)
	check(b.health == 200 and a.health == 200 and a.armor == 0 and a.position.z > 19, "client cannot set position, damage or gear")
	arena.accept_frame(9, {"tap_fire":true, "pitch":-0.12, "look":0.0})
	await frames(3)
	check(b.health == 173 and a.weapons.mag() == 29, "authority resolves a body hit against a vest")
	arena.accept_frame(9, {"fire":true, "pitch":-0.12})
	await frames(12)
	arena.accept_frame(9, {"grenade":true, "tap_grenade":true})
	await frames(12)
	arena.accept_frame(9, {})
	await frames(2)
	check(arena.state().flights.size() == 1 and arena._humans[0].gear.grenades == 0, "server accepts release after cook")
	b.take_damage(300, a.position, false, a)
	check(b.knocked and arena.state().actors[2].down, "down state replicated")
	var helper: Combatant = arena._actors[5]
	helper.position = b.position + Vector3.RIGHT
	for i in 21:
		arena.accept_frame(13, {"revive":true})
		await frames(15)
		if i == 2:
			check(arena.state().actors[3].target == 4 and helper.revive_progress > 0, "revive progress replicated")
	check(b.is_standing() and b.health == Combatant.REVIVE_HEALTH, "server revive updates health")
	arena.retire(13)
	check(not helper.is_alive(), "departed player no longer counts as standing")
	arena.queue_free()
	await frames(2)
	get_tree().quit(int(failures > 0))
