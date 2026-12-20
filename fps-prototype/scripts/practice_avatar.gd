extends "res://scripts/squad_operator.gd"
## A visual child of Player. The camera and the actor own their own transforms.

const PRONE_PITCH := 1.43
const PRONE := Transform3D(Basis(Vector3.RIGHT, -PRONE_PITCH), Vector3(0, 0.35, 0.77))

var _player: Player
var _shoot_left := 0.0
var _reload_duration := 0.0
var _fall_start := Transform3D.IDENTITY
var _fall_time := 0.0
var _kit: MeshInstance3D

func setup(player: Player) -> void:
	_player = player
	set_character(Settings.character)
	player.weapons.weapon_switched.connect(_on_switch)
	player.weapons.third_person_muzzle = muzzle_position
	player.weapons.shot_fired.connect(_on_shot)
	player.weapons.reload_started.connect(_on_reload)
	player.weapons.reload_finished.connect(_finish_reload)
	player.damaged.connect(func(_amount, _point): flinch())
	player.died.connect(_on_death)
	_equip_current()
	_process(0.0)

func _equip_current() -> void:
	var w := _player.weapons.current()
	equip(w.model, Settings.evo_level(w.id))

func _on_switch(_index: int, _weapon_name: String) -> void:
	_equip_current()
	_shoot_left = 0.0
	_kick = 0.0
	_throw = 1.0

func _on_shot(_origin: Vector3, _noise: float) -> void:
	_shoot_left = 0.31
	fire()

func _on_reload(duration: float) -> void:
	_reload_duration = duration
	reload_progress = 0.0
	_shoot_left = 0.0

func _finish_reload() -> void:
	_reload_duration = 0.0
	reload_progress = 0.0

func _on_death(_killer: Combatant) -> void:
	_fall_start = transform
	_fall_time = 0.0
	_finish_reload()

func _process(delta: float) -> void:
	if not _player:
		return
	visible = _player.third_person and not _player.camera_blocked
	if _kit and not _player.healing:
		_kit.hide()
	if _player.dead:
		_fall_time = minf(1.0, _fall_time + delta / 0.4)
		var fall := -PI * 0.5 if _fall_start.origin.z > 0.0 else PI * 0.5
		var rest := Transform3D(Basis(Vector3.RIGHT, fall), Vector3(0, 0.23, _fall_start.origin.z))
		transform = _fall_start.interpolate_with(rest, _fall_time * _fall_time)
		return
	crawling = _player.knocked
	reviving = is_instance_valid(_player.revive_target)
	unarmed = _player.weapons.unarmed
	heal_progress = _player.heal_progress
	turn_rate = _player.look_velocity.x
	carry_side = 1.0
	var prone := _player.stance == Player.Stance.PRONE
	transform = PRONE if crawling or prone else Transform3D.IDENTITY
	if not crawling:
		if _player.stance == Player.Stance.CROUCH:
			position.y = -0.5
		if prone:
			position += _player._lean_offset * _player.global_basis
		elif not is_zero_approx(_player.lean):
			var side := _player._lean_offset * _player.global_basis
			transform = transform.rotated(Vector3.UP.cross(side.normalized()), side.length() / _player._eye_level())
	_shoot_left = maxf(0.0, _shoot_left - delta)
	if crawling or reviving or unarmed or _player.healing:
		_finish_reload()
	elif _reload_duration > 0.0:
		reload_progress = minf(1.0, reload_progress + delta / _reload_duration)
	if not visible:
		_shot_age = 1.0
		_aim = 0.0
		_revive = 0.0
		_turn = 0.0
		_travel = Vector3.ZERO
		_kick = 0.0
		_hit = 0.0
		_throw = 1.0
		return
	view_pitch = _player._pitch + _player._punch.x
	if prone:
		view_pitch += PRONE_PITCH
	var aiming := _player.weapons.ads_amount > 0.05 or _shoot_left > 0.0
	var motion := Vector3.ZERO if _player.frozen else _player.velocity * _player.global_basis
	animate(delta, motion, (aiming or prone) and _reload_duration <= 0.0, 1.0)
	if _player.healing and not crawling and not reviving:
		_show_kit()

func _step(i: int, side: float, torso: Transform3D, pace: float, sprint: float, strafe: float, pivot: float) -> void:
	if not _player or _player.stance == Player.Stance.STAND:
		super._step(i, side, torso, pace, sprint, strafe, pivot)
		return
	# Keep the feet planted while the local torso drops; the shared rig stays unchanged.
	var hip := torso.origin + Vector3(side * 0.108, -0.034, 0)
	var swing := sin(_stride) * side
	var lift := maxf(0.0, cos(_stride) * side) * pace
	if _player.stance == Player.Stance.PRONE:
		var knee := Vector3(side * 0.22, 0.55 - 0.13 * swing * pace, -0.32)
		var boot := Vector3(side * 0.16, 0.20 - 0.13 * swing * pace, -0.18 + 0.10 * lift)
		_leg(i, hip, knee, boot, Vector3(-0.48, 0, 0))
		return
	var ankle := Vector3(side * 0.18, 0.604 + 0.09 * lift, side * 0.09)
	ankle += _travel * (0.22 * swing)
	var knee := _bend(hip, ankle, Vector3(side * 0.45, 0, -1), 0.389)
	_leg(i, hip, knee, ankle, Vector3(-0.4 * lift, -side * 0.18, 0))

func _show_kit() -> void:
	if not _kit:
		# Share the viewmodel mesh but respect world depth and lighting.
		_kit = MeshInstance3D.new()
		_kit.mesh = WeaponController.medkit_mesh()
		var finish := StandardMaterial3D.new()
		finish.vertex_color_use_as_albedo = true
		finish.vertex_color_is_srgb = true
		_kit.material_override = finish
		add_child(_kit)
	_kit.show()
	_kit.position = rig.get_bone_pose(_arms[5]).origin + Vector3(0.085, -0.055, 0.025)
	_kit.rotation = Vector3(-0.18, 0.38, 0.09 * sin(heal_progress * TAU * 3.0))
