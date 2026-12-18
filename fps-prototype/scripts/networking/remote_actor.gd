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
