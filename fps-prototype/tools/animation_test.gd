extends Node3D

const Avatar := preload("res://scripts/practice_avatar.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)
	else:
		print("ok ", label)

func _ready() -> void:
	var player := preload("res://scenes/player.tscn").instantiate() as Player
	add_child(player)
	var body := Avatar.new()
	player.add_child(body)
	body.setup(player)
	player.third_person = false
	body._process(0.0)
	check(not body.visible, "no avatar in first person")
	player.third_person = true
	player.shoulder_blocked = true
	body._process(0.0)
	check(not body.visible, "no self-occlusion in tight corners")
	player.shoulder_blocked = false
	body._process(0.0)
	check(body.visible and body.find_children("*", "CollisionObject3D", true, false).is_empty(), "third person is cosmetic only")
	var rig := body.rig
	var chest := rig.find_bone("Chest")
	var hand := rig.find_bone("HandL")
	var boot := rig.find_bone("BootR")
	var idle := rig.get_bone_pose(chest)
	var planted := rig.get_bone_pose(boot)
	body._process(0.3)
	check(not idle.is_equal_approx(rig.get_bone_pose(chest)), "idle breathing")
	player.look_velocity.x = 5.0
	body._process(0.2)
	check(rig.get_bone_pose(boot).basis.get_euler().y > 0.0 and rig.get_bone_pose(chest).basis.get_euler().y > 0.0,
			"turning in place pivots the boots and twists the torso")
	player.look_velocity = Vector2.ZERO
	player.velocity = Vector3.FORWARD * player.walk_speed
	body._process(0.35)
	var jog := rig.get_bone_pose(chest)
	check(not planted.is_equal_approx(rig.get_bone_pose(boot)), "jog cycle")
	player.velocity = Vector3.FORWARD * player.sprint_speed
	body._process(0.35)
	check(rig.get_bone_pose(chest).basis.get_euler().x < jog.basis.get_euler().x - 0.12, "sprint leans forward")
	for direction in [-1.0, 1.0]:
		player.velocity = Vector3.RIGHT * direction * player.walk_speed
		body._process(0.4)
		var foot := rig.get_bone_pose(boot)
		check(foot.origin.x > 0.0 and foot.basis.get_euler().y * direction < -0.3,
				"strafe %s keeps a wide, directional stance" % direction)
	player.velocity = Vector3.ZERO
	player.weapons.unarmed = true
	body._process(0.4)
	check(rig.get_bone_pose_scale(body.prop).x < 0.01 and rig.get_bone_pose(hand).origin.y > 1.2,
			"holstering hides the pistol and raises a guard")
	player.weapons.unarmed = false
	player.heal_progress = 0.25
	body._process(0.3)
	var wrap := rig.get_bone_pose(hand).origin
	player.heal_progress = 0.4
	body._process(0.3)
	check(rig.get_bone_pose_scale(body.prop).x < 0.01 and body._kit.visible and wrap.distance_to(rig.get_bone_pose(hand).origin) > 0.08,
			"medkit replaces the weapon and hands work the dressing")
	player.heal_progress = 0.0
	body._process(0.2)
	check(not body._kit.visible and rig.get_bone_pose_scale(body.prop).x > 0.9, "ending treatment restores carry")
	player.weapons.set_loadout(Catalog.weapon(&"rifle"))
	_test_movement(player, body)
	for side in [-1.0, 1.0]:
		player._shoulder_blend = side
		body._process(0.3)
		var tip := rig.get_bone_pose(body.prop) * (Vector3.FORWARD * body._tip)
		check(tip.x * side > 0.32, "rifle clears the operator on shoulder %s" % side)
		player.weapons.ads_amount = 1.0
		body._process(0.3)
		check(absf(rig.get_bone_pose(body.prop).basis.z.x) < 0.01, "aim removes the carry angle")
		player.weapons.ads_amount = 0.0
	player.weapons.set_loadout(Catalog.weapon(&"smg"))
	body._process(0.5)
	check(body.prop == rig.find_bone("Smg") and rig.get_bone_pose_scale(rig.find_bone("Pistol")).x < 0.01, "switched prop replaces sidearm")
	var carry := rig.get_bone_pose(body.prop)
	player.weapons.ads_amount = 1.0
	body._process(0.25)
	var aimed := rig.get_bone_pose(body.prop)
	check(aimed.origin.y > carry.origin.y + 0.2, "aim raises hands")
	player.weapons.shot_fired.emit(Vector3.ZERO, 1.0)
	body._process(0.02)
	check(rig.get_bone_pose(body.prop).origin.z > aimed.origin.z + 0.02, "shot kick")
	player.weapons.ads_amount = 0.0
	player.weapons.reload_started.emit(2.0)
	body._process(1.0)
	check(rig.get_bone_pose(body.prop).basis.get_euler().z > 0.5, "reload tips prop")
	player.weapons.reload_finished.emit()
	body.throw_item()
	body._process(0.1)
	check(rig.get_bone_pose(hand).origin.y > 1.7, "overhand throw")
	body._process(0.5)
	check(rig.get_bone_pose(hand).origin.y < 1.5, "returns to carry")
	for kind in [&"m1887", &"m590"]:
		_test_shotgun(player, body, kind)
	player.weapons.set_loadout(null)
	body._process(0.1)
	check(not body._shotgun and body.prop == rig.find_bone("Pistol"), "switch removes custom prop")
	var bot := preload("res://scenes/bot.tscn").instantiate() as Bot
	bot.team = player.team
	add_child(bot)
	bot.frozen = false
	bot._reload_left = bot._weapon.reload_time * 0.5
	bot._process(0.3)
	var operator := bot._operator
	check(operator.rig.get_bone_pose(operator.prop).basis.get_euler().z > 0.5, "bot reload pose")
	bot._reload_left = 0.0
	bot.revive_target = player
	bot._process(0.3)
	check(operator.rig.get_bone_pose(chest).origin.y < 0.6, "bot kneels for revive")
	bot.revive_target = null
	bot.take_damage(999, Vector3.ZERO)
	var hit_transform := bot.hit_head.transform
	bot._process(0.3)
	var down := operator.rig.get_bone_pose(hand)
	bot.velocity = Vector3.FORWARD * Combatant.CRAWL_SPEED
	bot._process(0.2)
	check(bot.knocked and down.origin.z < -0.4 and not down.is_equal_approx(operator.rig.get_bone_pose(hand)), "downed bot crawls")
	check(bot.hit_head.transform == hit_transform and bot.hit_body.transform == hit_transform, "poses leave damage zones alone")
	player.revive_target = bot
	body._process(0.3)
	check(rig.get_bone_pose(chest).origin.y < 0.6, "player kneels for revive")
	player.revive_target = null
	bot._clear_knock()
	player.take_damage(999, Vector3.ZERO)
	body._process(0.2)
	check(player.knocked and body.rotation.x < -1.4 and rig.get_bone_pose_scale(body.prop).x < 0.01, "player goes prone without the prop")
	player._clear_knock()
	body._process(0.3)
	check(body.transform == Transform3D.IDENTITY and rig.get_bone_pose_scale(body.prop).x > 0.9, "standing restores the prop")
	player.rules.knock_revive = false
	player.take_damage(999, Vector3.ZERO)
	body._process(0.45)
	check(player.dead and body.rotation.x > 1.5, "death fall")
	player.reset_for_round(Vector3.ZERO, 0.0)
	body._process(0.3)
	check(body.transform == Transform3D.IDENTITY, "round reset clears fall")
	get_tree().quit(failures)

func _test_movement(player: Player, body: Avatar) -> void:
	var rig := body.rig
	var head := rig.find_bone("Head")
	var foot := rig.find_bone("BootR")
	var left := rig.find_bone("BootL")
	var collider: CollisionShape3D = player.get_node("CollisionShape3D")
	var original := collider.transform
	player.stance = Player.Stance.CROUCH
	body._process(0.05)
	var midway := rig.get_bone_pose(head).origin.y
	body._process(0.25)
	var low := rig.get_bone_pose(head).origin
	check(midway > low.y and midway < Player.CONFIG.eyes.x and absf(low.y - Player.CONFIG.eyes.y) < 0.06
			and rig.get_bone_pose(foot).origin.y < 0.12, "crouch lowers the head smoothly over planted feet")
	for side in [-1.0, 1.0]:
		player.lean_amount = side
		body._process(0.2)
		var offset := rig.get_bone_pose(head).origin.x - low.x
		check(absf(offset - side * Player.CONFIG.lean_distance) < 0.04 and rig.get_bone_pose(foot).origin.y < 0.12,
				"lean %s tracks the eye offset without shifting the feet" % side)
	player.lean_amount = 0.0
	player.stance = Player.Stance.PRONE
	body._process(0.3)
	var prone := rig.get_bone_pose(head).origin
	var boot := rig.get_bone_pose(foot).origin
	var carry := rig.get_bone_pose(body.prop)
	check(prone.distance_to(Player.pose_offset(Player.Stance.PRONE, 0.0, true)) < 0.05 and boot.z > 0.95
			and body.transform == Transform3D.IDENTITY and carry.basis.x.length() > 0.9, "prone faces forward with feet behind and rifle visible")
	player.weapons.ads_amount = 1.0
	body._process(0.3)
	var aimed := rig.get_bone_pose(body.prop)
	check(aimed.origin.y > carry.origin.y and absf(aimed.basis.z.x) < 0.01, "prone raises the rifle to aim")
	player.rotation.y = PI * 0.5
	player.velocity = player.global_basis.x * Player.CONFIG.prone_speed
	body._process(0.25)
	var step := rig.get_bone_pose(foot).origin
	body._process(0.25)
	check(body._travel.x > 0.1 and absf(body._travel.z) < 0.01 and not step.is_equal_approx(rig.get_bone_pose(foot).origin),
			"prone strafe steps in body space")
	player.rotation.y = 0.0
	player.velocity = Vector3.ZERO
	player.weapons.ads_amount = 0.0
	player.stance = Player.Stance.STAND
	player.vault_progress = 0.5
	body._process(0.4)
	check(rig.get_bone_pose(foot).origin.y > 0.3 and rig.get_bone_pose(left).origin.y > 0.5, "vault tucks both legs")
	body.throw_item()
	body._process(0.1)
	check(rig.get_bone_pose(rig.find_bone("HandL")).origin.y > 1.5, "throw overrides the vault brace")
	player.vault_progress = 0.0
	body._process(0.5)
	check(rig.get_bone_pose(foot).origin.y < 0.12 and collider.transform == original, "landing plants boots without posing collision")

func _test_shotgun(player: Player, body: Avatar, kind: StringName) -> void:
	var controller := player.weapons
	var weapon := Catalog.weapon(kind)
	controller.set_loadout(weapon)
	body._process(0.25)
	var first := controller._models[0] as MeshInstance3D
	var third := body._shotgun
	var shop := WeaponController.Art.preview(kind)
	var part: MeshInstance3D = first.get_node("Action")
	var prop: MeshInstance3D = third.get_node("Action")
	check(first.mesh == third.mesh and third.mesh == shop.mesh and part.mesh == shop.get_node("Action").mesh,
			kind + " shares art across all views")
	check(third.material_override != null and third.visible and body.rig.get_bone_pose_scale(body.prop).x < 0.01,
			kind + " visible world prop replaces rifle")
	shop.free()
	controller._cooldown = weapon.fire_interval
	controller._since_shot = 0.125
	controller._animate(0.0)
	controller.shot_fired.emit(Vector3.ZERO, 1.0)
	body._process(0.125)
	var moves := part.position.z > 0.1 if kind == &"m590" else part.rotation.x > 0.9
	check(moves and part.transform.is_equal_approx(prop.transform), kind + " shot cycles both views")
	controller._cooldown = 0.0
	controller._animate(0.0)
	body._process(0.35)
	check(part.transform == Transform3D.IDENTITY and prop.transform == Transform3D.IDENTITY, kind + " action settles")
	controller._mags[0] = 0
	controller.start_reload()
	var elapsed := weapon.reload_time * (0.44 if kind == &"m590" else 0.72)
	controller._update_reload(elapsed)
	controller._animate(0.0)
	body._process(elapsed)
	check(part.transform != Transform3D.IDENTITY and part.transform.is_equal_approx(prop.transform),
			kind + " reload cycles both views")
	controller._update_reload(weapon.reload_time)
	controller._animate(0.0)
	body._process(0.01)
	check(part.transform == Transform3D.IDENTITY and prop.transform == Transform3D.IDENTITY, kind + " reload resets")
	body.crawling = true
	body.animate(0.1, Vector3.ZERO, false)
	check(not third.visible, kind + " hidden while crawling")
