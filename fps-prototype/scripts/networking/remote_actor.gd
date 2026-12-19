extends Combatant
## Visual replica. No AI, local damage, bleed timers, or movement decisions.

const Operator := preload("res://scripts/squad_operator.gd")
const PRONE := Transform3D(Basis(Vector3.RIGHT, -1.43), Vector3(0, 0.35, 0.77))
var nickname: String
var model: Node3D
var avatar: Operator
var weapon: WeaponData
var _kit: MeshInstance3D
var _goal := Vector3.ZERO
var _yaw := 0.0
var _aim := false
var _burst := 0.0
var _level := 0
var _hit_pose: HitPose

# The authority and its replica use the same shot geometry, independent of animation.
class HitPose:
	var _head: CollisionShape3D
	var _body: CollisionShape3D
	var _standing: CapsuleShape3D
	var _standing_y: float
	var _stance := -1
	var _lean := 0.0

	func _init(actor: Combatant) -> void:
		_head = actor.get_node("HitHead/CollisionShape3D")
		_body = actor.get_node("HitBody/CollisionShape3D")
		_standing = _body.shape
		_standing_y = _body.position.y
		_body.shape = _standing.duplicate()

	func update(stance: int, lean: float) -> void:
		if stance == _stance and lean == _lean:
			return
		_head.position = Player.pose_offset(stance, lean, true)
		_body.position.x = Player.pose_offset(stance, lean, false).x
		if stance != _stance:
			var capsule: CapsuleShape3D = _body.shape
			var height: float = Player.CONFIG.heights[stance]
			var prone := stance == Player.Stance.PRONE
			var drop: float = 0.0 if prone else Player.CONFIG.heights.x - height
			capsule.radius = minf(_standing.radius, height * 0.5)
			capsule.height = _standing.height - drop
			_body.rotation.x = -PI * 0.5 if prone else 0.0
			_body.position.y = height * 0.5 if prone else _standing_y - drop * 0.5
			_body.position.z = _head.position.z + capsule.height * 0.5 if prone else 0.0
		_stance = stance
		_lean = lean

func setup(key: int, side: int, label: String, ally: bool) -> void:
	team = side
	nickname = label
	add_to_group("combatants")
	model = $Model
	weapon = Catalog.weapon(Catalog.SIDEARM_ID)
	avatar = Operator.new(side, weapon.model, key % 4)
	model.add_child(avatar)
	if ally:
		var tag := Label3D.new()
		tag.text = label
		tag.modulate = Color("92edff")
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.no_depth_test = true
		tag.position.y = 2.15
		tag.font_size = 34
		tag.fixed_size = true
		tag.pixel_size = 0.001
		model.add_child(tag)

func is_alive() -> bool:
	return health > 0

func aim_point(head: bool) -> Vector3:
	if not _hit_pose or knocked:
		return super.aim_point(head)
	return to_global(Player.pose_offset(avatar.stance, avatar.lean_amount, head))

func update(row: Dictionary, snap: bool) -> void:
	health = row.hp
	armor = row.vest
	visible = is_alive()
	collision_layer = 4 if visible else 0
	knocked = row.down
	model.transform = PRONE if knocked else Transform3D.IDENTITY
	for zone in [$HitHead, $HitBody]:
		zone.collision_layer = HIT_LAYERS[team] if visible else 0
		zone.transform = model.transform
	if not visible:
		return
	if row.has("stance"):
		if not _hit_pose:
			_hit_pose = HitPose.new(self)
			$CollisionShape3D.shape = $CollisionShape3D.shape.duplicate()
		if avatar.stance != row.stance:
			var height: float = Player.CONFIG.heights[row.stance]
			$CollisionShape3D.shape.height = height
			$CollisionShape3D.position.y = height * 0.5
		avatar.stance = row.stance
		avatar.lean_amount = row.lean
		avatar.vault_progress = row.vault
		_hit_pose.update(Player.Stance.STAND if knocked else avatar.stance, 0.0 if knocked else avatar.lean_amount)
	_goal = Vector3(row.p[0], row.p[1], row.p[2])
	_yaw = row.yaw
	velocity = Vector3(row.v[0], row.v[1], row.v[2])
	if snap or position.distance_squared_to(_goal) > 9:
		position = _goal
		rotation.y = _yaw
		reset_physics_interpolation()
	if StringName(row.weapon) != weapon.id or _level != row.get("evo", 0):
		weapon = Catalog.weapon(row.weapon)
		_level = row.get("evo", 0)
		avatar.equip(weapon.model, _level)
	avatar.crawling = knocked
	avatar.reviving = row.revive > 0
	avatar.unarmed = row.get("unarmed", false)
	avatar.heal_progress = row.get("heal", 0.0)
	if avatar.heal_progress > 0.0 and not _kit:
		var hand := BoneAttachment3D.new()
		avatar.rig.add_child(hand)
		hand.bone_name = &"HandR"
		_kit = MeshInstance3D.new()
		_kit.mesh = WeaponController.medkit_mesh()
		var finish := StandardMaterial3D.new()
		finish.vertex_color_use_as_albedo = true
		finish.vertex_color_is_srgb = true
		_kit.material_override = finish
		_kit.position = Vector3(0.025, -0.08, 0.02)
		hand.add_child(_kit)
	if _kit:
		_kit.visible = avatar.heal_progress > 0.0
	avatar.view_pitch = row.get("pitch", 0.0)
	avatar.reload_progress = 1.0 - float(row.reload) / weapon.reload_time if row.reload > 0 else 0.0
	_aim = row.get("ads", 0.0) > 0.05

func fire(end: Vector3) -> void:
	var tip := avatar.fire()
	Fx.flash(tip, Color("ffcd82"))
	if _level > 0:
		Fx.frost_trail(tip, end, Settings.Evo.accent(weapon.id))
	else:
		Fx.tracer(tip, end)
	SFX.play_3d(weapon.sfx, tip, -3, weapon.sfx_pitch)
	_burst = 0.28

func _physics_process(dt: float) -> void:
	if not visible:
		return
	position = position.lerp(_goal, 1.0 - exp(-23 * dt))
	rotation.y = lerp_angle(rotation.y, _yaw, 1.0 - exp(-22 * dt))
	_burst = maxf(0.0, _burst - dt)
	avatar.animate(dt, velocity * global_basis, _aim or _burst > 0.0, 1.0)
