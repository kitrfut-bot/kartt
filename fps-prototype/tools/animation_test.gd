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
	player.velocity = Vector3.FORWARD * 5.0
	body._process(0.12)
	check(not planted.is_equal_approx(rig.get_bone_pose(boot)), "run cycle")
	player.velocity = Vector3.ZERO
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
