extends Node

var failures := 0

func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
	print("ok " if value else "FAIL ", label)

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _test_room_mods() -> void:
	var setup := PracticeRules.new()
	setup.blue_size = 1
	setup.red_size = 3
	setup.grenades = -1
	setup.headshot_only = true
	setup.knock_revive = false
	var data := setup.to_room_dict()
	var decoded := PracticeRules.from_room_dict(JSON.parse_string(JSON.stringify(data)))
	check(decoded != null and decoded.to_room_dict() == data, "room mods survive JSON transport")
	data.round_time = 45.5
	check(PracticeRules.from_room_dict(data) == null, "fractional times rejected")
	data.round_time = 301
	check(PracticeRules.from_room_dict(data) == null, "out-of-range times rejected")
	data.round_time = 45
	data.friendly_fire = 1
	check(PracticeRules.from_room_dict(data) == null, "only boolean toggles accepted")

	var room := preload("res://scripts/rooms/room.gd").new("TEST", 1, setup, false)
	for id in range(1, 5):
		check(room.join(id, "Test").is_empty(), "can join uneven team lobby: %d" % id)
		room.players[id].ready = true
	check(room.players[3].team == 1 and room.players[4].team == 1 and not room.join(5, "Extra").is_empty(),
		"seats respect each team's size")
	var changed := setup.locked_copy()
	changed.red_size = 2
	check(not room.update_rules(1, changed, true).is_empty() and room.start_error(1).is_empty(),
		"host cannot remove occupied slots")
	changed.red_size = 4
	check(not room.update_rules(2, changed, true).is_empty() and not room.bots, "only the host can change mods")
	check(room.update_rules(1, changed, true).is_empty() and room.bots and not room.start_error(1).is_empty(),
		"host can add slots and enable bots; players must ready up again")

func _test_active_mods(friendly: bool) -> void:
	var arena := preload("res://server/arena.gd").new()
	add_child(arena)
	var setup := PracticeRules.new()
	setup.blue_size = 3
	setup.red_size = 2
	setup.rounds_to_win = 1
	setup.buy_time = 5
	setup.round_time = 30
	setup.starting_coins = 1971
	setup.unlimited_ammo = true
	setup.grenades = -1
	setup.friendly_fire = friendly
	setup.headshot_only = not friendly
	setup.knock_revive = false
	setup.bot_difficulty = 2
	arena.setup(setup, true, [
		{"name":"Blue A", "id":1, "team":0, "evo":{&"pistol":7}}, {"name":"Blue B", "id":2, "team":0},
		{"name":"Red A", "id":3, "team":1}, {"name":"Red B", "id":4, "team":1}])
	var bot: Bot = arena._actors[2]
	bot.set_physics_process(false)
	check(arena.state().actors.size() == 5 and bot.rules.bot_difficulty == 2, "uneven team and bot mods apply at spawn")
	for key in [0, 1, 4, 5]:
		var human = arena._humans[key]
		check(arena.sim.coins[key] == 1971 and human.gear.grenades == -1 and human.body.weapons.reserve() == -1,
			"custom credits and unlimited stock for live seat %d" % key)
	check(arena.sim.ticks_left == 5 * RoundSimulation.HZ, "custom buy timer")
	for id in [1, 2, 3, 4]:
		arena.accept_frame(id, {"ready":true})
	check(arena.sim.ticks_left == 30 * RoundSimulation.HZ, "custom round timer")
	for key in [0, 4]:
		arena._actors[key].teleport(Vector3(3 - key, 0.1, 20), 0)
		arena._actors[key + 1].teleport(Vector3(3 - key, 0.1, 16), 0)
	await frames(10)
	for id in [1, 3]:
		arena.accept_frame(id, {"tap_fire":true, "pitch":-0.12})
	await frames(3)
	for key in [0, 4]:
		var source: Player = arena._actors[key]
		var ally: Player = arena._actors[key + 1]
		check((ally.health < ally.max_health) == friendly and source.health == source.max_health,
			"friendly fire %s on team %d excludes self" % [friendly, source.team])
	if not friendly:
		for key in [0, 4]:
			var source: Player = arena._actors[key]
			var ally: Player = arena._actors[key + 1]
			var rival: Player = arena._actors[4 - key]
			check(ally.take_damage(20, ally.position, true, source).is_empty(), "teammates protected even on headshots")
			var body_hit := rival.take_damage(20, rival.position, false, source)
			check(body_hit.get("blocked", false) and rival.health == rival.max_health, "body hit blocked by custom rule")
			rival.take_damage(20, rival.position, true, source)
			check(rival.health == rival.max_health - 20, "headshot accepted by custom rule")
		arena.queue_free()
		await frames(2)
		return
	var eliminations := []
	arena.effect.connect(func(event):
		if event.type == "death":
			eliminations.append(event))
	var red: Player = arena._actors[4]
	red.take_damage(300, red.position, false, arena._actors[0])
	check(red.dead and not red.knocked, "revive disabled even with a teammate standing")
	arena._actors[5].take_damage(300, red.position, false, arena._actors[0])
	check(eliminations.size() == 2 and not eliminations[0].last and eliminations[1].last
		and eliminations[1].gun == &"pistol" and eliminations[1].evo == 7, "server links Quatra to the final enemy and killer's finish")
	await frames(285)
	check(arena.sim.phase == RoundSimulation.Phase.MATCH_END and arena.sim.score == [1, 0],
		"first-to-one ends the actual match")
	arena.queue_free()
	await frames(2)

func _test_remote_hands(fists: Dictionary, healing: Dictionary, healed: Dictionary) -> void:
	var proxy = preload("res://scenes/bot.tscn").instantiate()
	proxy.set_script(preload("res://scripts/networking/remote_actor.gd"))
	add_child(proxy)
	proxy.setup(0, 0, "Blue", false)
	proxy.update(fists, true)
	check(proxy.avatar.unarmed, "remote players see fists")
	proxy.update(healing, false)
	proxy._physics_process(1.0 / 60.0)
	check(not proxy.avatar.unarmed and proxy.avatar.heal_progress == healing.heal and proxy._kit.visible,
		"remote players see the active medkit")
	proxy.update(healed, false)
	check(not proxy._kit.visible and proxy.avatar.heal_progress == 0, "remote treatment clears on completion")
	proxy.free()

func _test_movement(arena) -> void:
	var player: Player = arena._actors[0]
	var head: CollisionShape3D = player.get_node("HitHead/CollisionShape3D")
	var torso: CollisionShape3D = player.get_node("HitBody/CollisionShape3D")
	var rival: CollisionShape3D = arena._actors[4].get_node("HitBody/CollisionShape3D")
	arena.accept_frame(9, {"seq":1, "tap_crouch":true, "lean_right":true, "pitch":9.0})
	await frames(4)
	var crouch: Dictionary = arena.state().actors[0]
	check(crouch.ack == 1 and crouch.stance == Player.Stance.CROUCH and crouch.lean > 0.0
		and crouch.pitch == Player.MAX_PITCH, "one crouch tap and held right lean survive multiple ticks")
	check(head.global_position.is_equal_approx(player.aim_point(true)) and torso.position.x > 0.0
		and torso.shape.height < rival.shape.height, "leaning crouch moves only that player's shot zones")
	arena.accept_frame(9, {"lean_left":true, "pitch":-9.0})
	await frames(10)
	check(player.lean_amount < 0.0 and player._pitch == Player.MIN_PITCH, "left lean and lower pitch limit")
	arena.accept_frame(9, {"tap_prone":true, "yaw":0.8, "stance":0, "lean":1.0, "vault":0.5})
	await frames(3)
	var prone: Dictionary = arena.state().actors[0]
	check(prone.stance == Player.Stance.PRONE and prone.lean == 0.0 and prone.vault == 0.0
		and prone.yaw == player.rotation.y and prone.view_yaw == 0.8 and prone.yaw != prone.view_yaw,
		"authority decides prone pose and keeps body and view yaw distinct")
	var proxy := preload("res://scenes/bot.tscn").instantiate()
	proxy.set_script(preload("res://scripts/networking/remote_actor.gd"))
	add_child(proxy)
	proxy.setup(0, 0, "Blue", false)
	proxy.update(crouch, true)
	check(proxy.avatar.stance == crouch.stance and proxy.avatar.lean_amount == crouch.lean,
		"remote operator receives stance and lean")
	proxy.update(prone, false)
	check(proxy.get_node("HitHead/CollisionShape3D").global_position.is_equal_approx(proxy.aim_point(true))
		and head.global_position.is_equal_approx(player.aim_point(true)) and head.position.z < 0.0
		and proxy.get_node("HitBody/CollisionShape3D").transform.is_equal_approx(torso.transform),
		"prone shot zones match on the server and remote operator")
	proxy.free()
	arena.accept_frame(9, {"tap_prone":true, "lean_right":1})
	await frames(3)
	check(player.stance == Player.Stance.STAND and player.lean_amount == 0.0
		and torso.shape.height == rival.shape.height, "stand restores hitboxes and non-boolean lean is rejected")

func _ready() -> void:
	_test_room_mods()
	await _test_active_mods(false)
	await _test_active_mods(true)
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
	await _test_movement(arena)
	arena.accept_frame(9, {"tap_fire":true, "pitch":-0.12, "look":0.0})
	await frames(3)
	check(b.health == 173 and a.weapons.mag() == 29, "authority resolves a body hit against a vest")
	arena.accept_frame(9, {"weapon":2.0, "fire":true})
	await frames(21)
	var fists: Dictionary = arena.state().actors[0]
	check(fists.unarmed and a.weapons.mag() == 29, "authority replicates fists without firing the stored gun")
	arena.accept_frame(9, {"weapon":0})
	await frames(21)
	check(not a.weapons.unarmed and a.weapons.mag() == 29, "authority draws the same gun after fists")
	a.take_damage(40, b.position, false, b)
	arena.accept_frame(9, {"tap_medkit":true, "medkits":9, "heal":1.0, "fire":true, "tap_reload":true})
	await frames(90)
	var healing: Dictionary = arena.state().actors[0]
	check(healing.medkits == 1 and healing.heal > 0.4 and healing.heal < 0.6 and healing.hp == 160
		and healing.mag == 29 and healing.reload == 0, "only the server advances healing and locks the gun")
	await frames(93)
	check(a.medkits == 0 and a.health == a.max_health and not a.healing, "server completes one timed heal")
	_test_remote_hands(fists, healing, arena.state().actors[0])
	arena.accept_frame(9, {"fire":true, "pitch":-0.12})
	await frames(12)
	arena.accept_frame(9, {"grenade":true, "tap_grenade":true})
	await frames(12)
	arena.accept_frame(9, {})
	await frames(2)
	check(arena.state().flights.size() == 1 and arena._humans[0].gear.grenades == 0, "server accepts release after cook")
	arena.accept_frame(12, {"tap_medkit":true})
	await frames(2)
	check(b.healing, "injured teammate can start a medkit")
	b.take_damage(300, a.position, false, a)
	check(b.knocked and arena.state().actors[2].down, "down state replicated")
	check(not b.healing and b.medkits == 1, "knock cancels a medkit without spending it")
	var helper: Combatant = arena._actors[5]
	helper.position = b.position + Vector3.RIGHT
	for i in 21:
		arena.accept_frame(13, {"revive":true})
		await frames(15)
		if i == 2:
			check(arena.state().actors[3].target == 4 and helper.revive_progress > 0, "revive progress replicated")
	check(b.is_standing() and b.health == Combatant.REVIVE_HEALTH, "server revive updates health")
	check(not b.healing and b.medkits == 1, "revive does not resume interrupted healing")
	arena.retire(13)
	check(not helper.is_alive() and arena.state().actors[3].hp == 0, "departed player no longer counts as standing")
	arena.queue_free()
	await frames(2)
	get_tree().quit(int(failures > 0))
