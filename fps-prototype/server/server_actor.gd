extends RefCounted
## Input adapter for the same Player, WeaponController and FieldGear used offline.

const PLAYER := preload("res://scenes/player.tscn")
const BOT := preload("res://scenes/bot.tscn")
const HitPose := preload("res://scripts/networking/remote_actor.gd").HitPose
const INPUT_TIMEOUT := 0.4
const TAPS := ["tap_jump", "tap_crouch", "tap_prone", "tap_fire", "tap_reload", "tap_grenade", "tap_medkit"]

var body: Player
var gear := FieldGear.new()
var ack := 0
var idle := 0.0
var _aim := Basis.IDENTITY
var _was_cooking := false
var _hit_pose: HitPose

func spawn(root: Node3D, rules: PracticeRules, team: int, point: Vector3) -> void:
	body = PLAYER.instantiate()
	body.network_driven = true
	body.in_match = true
	body.rules = rules
	body.team = team
	body.command = {"move": Vector2.ZERO}
	body.collision_mask = 1 | 2 | 4
	root.add_child(body)
	body.set_physics_process(false)
	body.set_process(false)
	body.weapons.set_process(false)
	body.reset_for_round(point, 0.0 if team == 0 else PI)
	_aim = body.global_basis
	# Reuse the arena's head and body shapes, without spawning AI.
	var template := BOT.instantiate()
	for zone in ["HitHead", "HitBody"]:
		var area: HitBox = template.get_node(zone)
		area.owner = null
		area.get_child(0).owner = null
		area.reparent(body, false)
		area.actor = body
		area.collision_layer = Combatant.HIT_LAYERS[team]
		body.weapons.hit_exclusions.append(area.get_rid())
	template.free()
	_hit_pose = HitPose.new(body)
	body.add_child(gear)
	gear.setup(body, true)
	gear.reset(rules.grenades)
	body.hurt.connect(_hurt)
	body.revived.connect(_revived)
	body.died.connect(_died)

func _hurt(_by, _amount, _head, down, _source) -> void:
	if down:
		_hit_pose.update(Player.Stance.STAND, 0.0)
		_pose(Transform3D(Basis(Vector3.RIGHT, -1.43), Vector3(0, 0.35, 0.77)))

func _revived(_helper) -> void:
	_pose(Transform3D.IDENTITY)
	_hit_pose.update(body.stance, body.lean_amount)

func _pose(pose: Transform3D) -> void:
	body.get_node("HitBody").transform = pose
	body.get_node("HitHead").transform = pose

func _died(_killer) -> void:
	body.set_deferred("collision_layer", 0)
	body.get_node("HitBody").set_deferred("collision_layer", 0)
	body.get_node("HitHead").set_deferred("collision_layer", 0)

static func _number(frame: Dictionary, key: String, limit: float) -> float:
	var value = frame.get(key, 0)
	if (value is int or value is float) and is_finite(value):
		return clampf(value, -limit, limit)
	return 0.0

func accept(frame: Dictionary) -> void:
	idle = 0.0
	ack = int(_number(frame, "seq", 2147483647))
	var cmd := body.command
	cmd.move = Vector2(_number(frame, "x", 1), _number(frame, "z", 1)).limit_length()
	body._yaw = _number(frame, "yaw", PI)
	body._pitch = clampf(_number(frame, "pitch", PI), Player.MIN_PITCH, Player.MAX_PITCH)
	_aim = Basis.from_euler(Vector3(body._pitch, _number(frame, "look", PI), 0.0))
	for key in ["sprint", "lean_left", "lean_right", "aim", "fire", "revive", "grenade"]:
		cmd[key] = frame.get(key) is bool and frame[key]
	for key in TAPS:
		if frame.get(key) is bool and frame[key]:
			cmd[key] = true
	var slot = frame.get("weapon")
	if (slot is int or slot is float) and slot >= 0 and slot <= WeaponController.FISTS and slot == int(slot):
		cmd.weapon = int(slot)

func tick(dt: float) -> void:
	if body.dead:
		return
	idle += dt
	var cmd := body.command
	if idle > INPUT_TIMEOUT:
		cmd.clear()
		cmd.move = Vector2.ZERO
	body._physics_process(dt)
	if not body.knocked:
		_hit_pose.update(body.stance, body.lean_amount)
	body.camera_rig.global_transform = Transform3D(_aim, body.aim_point(true))
	var hold: bool = cmd.get("grenade", false)
	if cmd.get("tap_grenade", false) or (hold and not _was_cooking):
		gear.begin_cook()
	if gear.cooking and not hold:
		gear.release_throw(-_aim.z)
	_was_cooking = hold
	if gear.cooking:
		cmd.fire = false
		cmd.tap_fire = false
	body.weapons._process(dt)
	for key in TAPS:
		cmd[key] = false

func equip(item: StringName) -> void:
	if item == Catalog.ARMOR_ID:
		body.add_armor(Catalog.ARMOR_POINTS)
	elif item == &"grenade":
		gear.add_charge(item)
	else:
		body.weapons.set_loadout(Catalog.weapon(item))
