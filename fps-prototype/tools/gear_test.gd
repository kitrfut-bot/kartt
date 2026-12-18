extends Node3D

const Gear := preload("res://scripts/field_gear.gd")
const START := Vector3(100, 6.05, 20)

var failures := 0
var counts: Array[int] = []
var launches: Array[int] = []
var blasts: Array[int] = []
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

func _tap(action := &"grenade") -> void:
	Input.action_press(action)
	await _ticks(2)
	Input.action_release(action)
	await _ticks(2)

func _box(point: Vector3, size: Vector3) -> void:
	var cover := StaticBody3D.new()
	cover.position = point
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	cover.add_child(collider)
	add_child(cover)

func _ready() -> void:
	var game = preload("res://scenes/main.tscn").instantiate()
	game.auto_start = false
	add_child(game)
	_box(START + Vector3.DOWN * 0.55, Vector3(80, 1, 80))
	player = game.player
	player.teleport(START, 0.0)
	gear = game.match_mgr.field_gear
	gear.changed.connect(func(count: int): counts.append(count))
	gear.reset(0)
	gear.add_charge(&"grenade")
	check(counts.back() == 1 and game.hud._charges.text.contains("1"), "stock changes reach the HUD")
	await _ticks(3)
	await _tap()
	gear.active = true
	player.frozen = true
	await _tap()
	check(gear.grenades == 1, "inactive or frozen players cannot use gear")
	player.frozen = false
	Input.action_press(&"grenade")
	await _ticks(2)
	player.dead = true
	await _ticks(2)
	Input.action_release(&"grenade")
	await _ticks(2)
	check(not gear.cooking and gear.grenades == 1 and player.weapons.is_processing(), "death cancels a held throw")
	player.dead = false
	await _test_hands()
	await _test_medkit()
	await _test_throw()
	await _test_damage()
	await _test_replication()
	await _test_overcook()
	get_tree().quit(1 if failures else 0)

func _test_hands() -> void:
	var w := player.weapons
	w.set_loadout(Catalog.weapon(&"rifle"))
	await _tap(&"fire")
	var mag := w.mag()
	await _tap(&"reload")
	check(w.is_reloading(), "reload starts before holstering")
	await _tap(&"fists")
	await _ticks(18)
	check(w.unarmed and w.selected_slot() == 2 and w.current().id == &"rifle" and not w.is_reloading(),
		"fists cancel reload without losing the current gun")
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _ticks(3)
	check(not player.sprinting and player.velocity.z < 0.0, "fists allow walking but not sprinting")
	Input.action_release("sprint")
	Input.action_release("move_forward")
	Input.action_press("aim")
	Input.action_press("fire")
	await _tap(&"reload")
	await _ticks(12)
	Input.action_release("aim")
	Input.action_release("fire")
	check(w.mag() == mag and w.ads_amount == 0.0 and not w.is_reloading(), "fists prevent shooting, aiming and reloading")
	await _tap(&"weapon_2")
	await _ticks(18)
	check(not w.unarmed and w.current().id == &"pistol", "direct slot draws the pistol from fists")
	await _tap(&"weapon_1")
	await _ticks(18)
	check(w.current().id == &"rifle" and w.mag() == mag, "direct slot restores rifle ammo")

func _test_medkit() -> void:
	var w := player.weapons
	await _tap(&"medkit")
	check(not player.healing and player.medkits == 1, "no medkit spent at full health")
	player.take_damage(65, START)
	Input.action_press("grenade")
	await _ticks(2)
	await _tap(&"medkit")
	check(gear.cooking and not player.healing, "holding a grenade prevents healing")
	gear.reset(1)
	Input.action_release("grenade")
	await _tap(&"medkit")
	player.take_damage(10, START)
	check(not player.healing and player.medkits == 1, "damage interrupts healing without consuming the kit")
	await _tap(&"medkit")
	player.frozen = true
	await _ticks(2)
	check(not player.healing and player.medkits == 1, "round freeze cancels healing")
	player.frozen = false
	player.replica = true
	await _tap(&"medkit")
	check(not player.healing, "a replica waits for server confirmation")
	player.replica = false
	var mag := w.mag()
	await _tap(&"reload")
	await _tap(&"medkit")
	await _tap(&"fists")
	await _tap(&"fire")
	await _ticks(65)
	check(player.heal_progress > 0.3 and player.heal_progress < 0.6 and player.health == player.max_health - 75,
		"medkit progresses over time without early health gain")
	check(not gear.begin_cook() and not w.is_reloading() and not w.unarmed and w.mag() == mag,
		"healing blocks firing, switching, reloading and grenades")
	await _ticks(110)
	check(player.health == player.max_health and player.medkits == 0 and not player.healing, "one medkit heals to full")
	player.take_damage(20, START)
	await _tap(&"medkit")
	check(not player.healing and player.medkits == 0, "empty stock prevents further healing")
	player.reset_for_round(START, 0.0)
	player.frozen = false
	check(player.medkits == 1 and not player.healing and not w.unarmed, "new rounds restore a kit and the sidearm")

func _test_throw() -> void:
	Input.action_press(&"grenade")
	await _ticks(30)
	var arc := gear._view._preview
	check(arc.visible and arc.multimesh.visible_instance_count > 1 and gear.grenades == 1, "hold previews the arc without spending")
	var end := gear._draw_arc()
	check(gear._view._held.visible and not gear._view._pull.visible and gear.cook_left < Gear.FUSE, "pin animation leads into timed cook")
	Input.action_release(&"grenade")
	await _ticks(3)
	check(not arc.visible and gear._orbs.size() == 1 and gear.grenades == 0, "release spends once")
	var flight := gear._orbs.front() as Gear.Flight
	var time := flight.remaining
	check(time < Gear.FUSE - 0.4 and gear._view._ui.danger.y < 0.0, "throw preserves cook time and warns ahead")
	gear.active = false
	await _ticks(12)
	check(time == flight.remaining, "inactive rounds freeze the fuse")
	gear.active = true
	await _ticks(51)
	check(flight.travel.y > 0.0 and not flight.resting, "projectile rebounds from the ground")
	await _ticks(103)
	check(flight.resting and flight.point.distance_to(end) < 0.02, "projectile settles at the preview endpoint")
	await _ticks(32)
	check(gear._orbs.is_empty() and gear._view._ui.danger == Vector2.ZERO, "fuse expires and clears the warning")
	await _tap()
	check(gear._orbs.is_empty() and gear.grenades == 0, "exhausted stock stays empty")
	gear.reset(-1)
	gear.add_charge(&"grenade")
	await _tap()
	await _tap()
	check(gear._orbs.size() == 1, "unlimited stock still has a cooldown")
	await _ticks(60)
	await _tap()
	check(gear._orbs.size() == 2 and counts.back() == -1, "unlimited stock recharges in one second")
	gear.reset(1)
	await _ticks(2)
	check(gear._orbs.is_empty() and gear._view._effects.get_child_count() == 0, "reset removes projectiles and effects")

func _test_damage() -> void:
	var center := START + Vector3.RIGHT * 12.0
	_box(center + Vector3(1.5, 1, 0), Vector3(0.3, 3, 2))
	var blocked := _bot(self, center + Vector3.RIGHT * 3.0)
	var close := _bot(self, center + Vector3.LEFT * 3.0)
	var armored := _bot(self, center + Vector3.BACK * 3.0)
	armored.armor = 100.0
	var far := _bot(self, center + Vector3.FORWARD * 4.5)
	var other := SubViewport.new()
	other.own_world_3d = true
	add_child(other)
	var foreign := _bot(other, center)
	await _ticks(3)
	gear._burst(center + Vector3.UP * 0.05)
	check(Gear.blast_damage(0.0) == 300.0 and Gear.blast_damage(Gear.RADIUS) == 0.0, "blast peaks at 300 and fades to zero")
	check(is_equal_approx(close.hp(), 50.0) and close.hp() < far.hp() and far.hp() < 200.0, "distance falloff uses 200 HP")
	check(is_equal_approx(armored.hp(), 87.5), "combatant applies 25 percent vest protection once")
	check(blocked.hp() == 200.0 and foreign.hp() == 200.0, "cover and other worlds block blast damage")
	other.queue_free()

func _test_replication() -> void:
	var server := Gear.new()
	add_child(server)
	server.setup(player, true)
	server.active = true
	server.reset(1)
	gear.replica = true
	server.launched.connect(func(id: int, point: Vector3, velocity: Vector3, left: float):
		launches.append(id)
		gear.play_launch(id, point, velocity, left))
	server.blasted.connect(func(id: int, point: Vector3):
		blasts.append(id)
		gear.play_blast(id, point))
	check(not server.release_throw(Vector3.FORWARD) and server.begin_cook() and not server.begin_cook(), "server validates input edges")
	await _ticks(12)
	check(not server.release_throw(Vector3.ZERO) and server.release_throw(Vector3.FORWARD), "invalid aim is rejected without spending")
	await _ticks(7)
	check(server.get_child_count() == 0 and gear._orbs.size() == 1 and server.grenades == 0, "server has no visuals and emits launch once")
	gear._orbs.front().remaining = 0.01
	await _ticks(3)
	check(gear._orbs.size() == 1 and blasts.is_empty(), "replica waits for an authoritative burst")
	await _ticks(194)
	check(launches.size() == 1 and launches == blasts and gear._orbs.is_empty(), "one reliable burst per launch")
	var hp := player.hp()
	gear.play_launch(999, START + Vector3.RIGHT, Vector3.ZERO, 0.5)
	await _ticks(2)
	check(gear._view._ui.danger.x > 0.9, "warning points right for a nearby grenade on the right")
	gear.play_launch(999, START + Vector3.LEFT, Vector3.ZERO, 0.3)
	await _ticks(2)
	check(gear._orbs.size() == 1 and gear._view._ui.danger.x < -0.9, "snapshot corrects the trajectory without duplicating the projectile")
	gear.play_blast(999, START)
	check(player.hp() == hp and player.trauma > 0.0, "replica plays shake but never applies damage")
	server.queue_free()
	gear.replica = false

func _test_overcook() -> void:
	gear.reset(1)
	Input.action_press(&"grenade")
	await _ticks(215)
	check(player.hp() == 0.0 and gear.grenades == 0 and not gear.cooking, "overcook consumes one and can kill the thrower")
	Input.action_release(&"grenade")
	await _ticks(2)
