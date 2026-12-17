extends Node3D

var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)
	else:
		print("ok ", label)

func _frames(count: int) -> void:
	for tick in count:
		await get_tree().physics_frame

func _box(pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
	return body

func _bot(parent: Node, side: int, pos: Vector3, difficulty := 1, friendly := false) -> Bot:
	var bot := preload("res://scenes/bot.tscn").instantiate() as Bot
	bot.team = side
	bot.rules.bot_difficulty = difficulty
	bot.rules.friendly_fire = friendly
	bot.position = pos
	bot.frozen = false
	parent.add_child(bot)
	bot.set_physics_process(false)
	return bot

func _ready() -> void:
	_box(Vector3.DOWN * 0.5, Vector3(200, 1, 200))
	var player := preload("res://scenes/player.tscn").instantiate() as Player
	add_child(player)
	var ally := _bot(self, 0, Vector3.RIGHT * 2)
	var foe := _bot(self, 1, Vector3.BACK * 55, 2)
	var other := SubViewport.new()
	other.own_world_3d = true
	add_child(other)
	var foreign := _bot(other, 0, Vector3.ZERO, 0, true)
	await _frames(4)
	check(ally.hit_body.collision_layer == 32 and foreign.hit_head.collision_layer == 32 and foe.hit_head.collision_layer == 8,
		"bot zones keep their team color regardless of friendly fire")
	check((player.weapons._hit_mask() & ally.hit_body.collision_layer) == 0, "allies excluded by default")
	player.rules.friendly_fire = true
	check((player.weapons._hit_mask() & ally.hit_body.collision_layer) != 0, "friendly fire includes allies")
	player.rules.friendly_fire = false
	check(foreign.reaction_time > ally.reaction_time and ally.reaction_time > foe.reaction_time, "difficulty adjusts reaction delay")
	foreign.take_damage(10, Vector3.ZERO, true, foe)
	check(foreign.health == 200, "cannot damage foreign world")
	ally.armor = Catalog.ARMOR_POINTS
	var hits := []
	ally.hurt.connect(func(_a, amount, head, down, source): hits.append([amount, head, down, source]))
	ally.take_damage(40.0, foe.position, false, foe)
	ally.take_damage(999.0, foe.position, true, foe)
	check(hits == [[30.0, false, false, &"bullet"], [170.0, true, true, &"bullet"]], "hurt counts HP loss after armor, capped before knock")
	check(ally.is_alive() and not ally.is_standing() and ally.hp() == 60.0 and ally.armor == 0.0 and ally.bleed_left == 30.0, "downed is alive but not standing")
	Input.action_press("revive")
	await _frames(45)
	check(player.revive_target == ally and player.revive_progress > 0.1, "hold begins nearby rescue")
	Input.action_release("revive")
	await _frames(2)
	check(player.revive_progress == 0.0, "release resets progress")
	Input.action_press("revive")
	await _frames(8)
	ally.take_damage(1.0, foe.position, false, foe)
	check(player.revive_progress == 0.0, "victim damage interrupts")
	await _frames(8)
	player.take_damage(1.0, foe.position, false, foe)
	check(player.revive_progress == 0.0, "rescuer damage interrupts")
	await _frames(8)
	var wall := _box(Vector3(1, 1.5, 0), Vector3(0.2, 3, 3))
	await _frames(3)
	check(player.revive_progress == 0.0, "cover blocks rescue")
	wall.queue_free()
	await _frames(6)
	ally.position.x = 4
	await _frames(2)
	check(player.revive_progress == 0.0, "leaving range interrupts")
	var rescues := []
	ally.revived.connect(func(helper): rescues.append(helper))
	ally.position.x = 2
	await _frames(299)
	check(ally.knocked and player.revive_progress > 0.99, "no early revival")
	await _frames(1)
	Input.action_release("revive")
	check(ally.is_standing() and ally.health == 60.0 and rescues == [player], "five seconds revives once at 60 HP")
	ally.position.x = 6
	ally.take_damage(99, foe.position, true, foe)
	ally.set_physics_process(true)
	await _frames(30)
	check(ally.position.x < 5.7 and ally.velocity.length() <= 1.21, "downed bot crawls toward ally")
	var deaths := []
	ally.died.connect(func(_b, head, killer): deaths.append([head, killer]))
	ally.take_damage(99, foe.position, false, foe)
	ally.take_damage(99, foe.position, true, foe)
	check(not ally.is_alive() and deaths == [[false, foe]], "finish has one terminal event")
	var medic := _bot(self, 0, Vector3.LEFT * 4)
	player.take_damage(999.0, foe.position, true, foe)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	Input.action_press("jump")
	await _frames(18)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	Input.action_release("jump")
	check(player.knocked and not player.sprinting and player.position.z < -0.2 and player.position.y < 0.1 and player.velocity.length() <= 1.21, "downed player crawls but cannot sprint or jump")
	medic.set_physics_process(true)
	await _frames(360)
	check(player.is_standing() and player.health == 60.0 and player.weapons.visible, "bot approaches and revives player")
	medic.set_physics_process(false)
	player.died.connect(func(killer): deaths.append([player.last_head, killer]))
	player.take_damage(999, foe.position, true, foe)
	foe.take_damage(999, medic.position, false, medic)
	await _frames(1799)
	check(player.knocked and player.is_alive() and player.bleed_left > 0.0, "still down before thirty seconds")
	await _frames(1)
	check(not player.is_alive() and is_instance_valid(foe) and deaths.back() == [true, foe], "bleed credits original downer after their death")
	player.reset_for_round(Vector3.ZERO, 0.0)
	check(player.is_standing() and player.bleed_left == 0.0 and player.health == 200.0, "round resets down state")
	player.frozen = false
	player.rules.knock_revive = false
	player.take_damage(999, Vector3.ZERO)
	medic.take_damage(999, Vector3.ZERO)
	check(not player.is_alive() and not medic.is_alive(), "disabled knock or no local standing ally means immediate elimination")
	player.reset_for_round(Vector3.ZERO, 0.0)
	player.frozen = false
	player.rules.headshot_only = true
	var shooter := _bot(self, 1, Vector3.BACK * 3, 2)
	shooter.target = player
	var blocked := player.take_damage(20.0, shooter.position, false, shooter)
	check(blocked.get("blocked", false) and player.health == 200.0, "player ignores body hit in headshot mode")
	player.take_damage(20.0, shooter.position, false, shooter, &"grenade")
	check(player.health == 180.0, "player still takes blast damage")
	seed(42)
	for shot in 30:
		shooter._fire()
		if player.last_head:
			break
	var head_damage := Ballistics.shot_damage(Catalog.weapon(shooter.weapon_id), 3.0, true)
	check(player.last_head and player.health == 180.0 - head_damage, "bot uses shared head damage in headshot-only mode")
	get_tree().quit(int(failures > 0))
