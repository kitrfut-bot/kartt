extends "res://scripts/squad_operator.gd"
## A visual child of Player. The camera and the actor own their own transforms.

const PRONE := Transform3D(Basis(Vector3.RIGHT, -1.43), Vector3(0, 0.35, 0.77))

var _player: Player
var _shoot_left := 0.0
var _reload_duration := 0.0
var _fall_start := Transform3D.IDENTITY
var _fall_time := 0.0
var _kit: MeshInstance3D

func setup(player: Player) -> void:
	_player = player
	player.weapons.weapon_switched.connect(_on_switch)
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
	visible = _player.third_person and not _player.shoulder_blocked
	if _kit and not _player.healing:
		_kit.hide()
	if _player.dead:
		_fall_time = minf(1.0, _fall_time + delta / 0.4)
		var fall := -PI * 0.5 if _fall_start.origin.z > 0.0 else PI * 0.5
		var rest := Transform3D(Basis(Vector3.RIGHT, fall), Vector3(0, 0.23, _fall_start.origin.z))
		if _prone > 0.5:
			rest = Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, -0.07, 0))
		transform = _fall_start.interpolate_with(rest, _fall_time * _fall_time)
		return
	crawling = _player.knocked
	reviving = is_instance_valid(_player.revive_target)
	stance = _player.stance
	lean_amount = _player.lean_amount
	vault_progress = _player.vault_progress
	unarmed = _player.weapons.unarmed
	heal_progress = _player.heal_progress
	turn_rate = _player.look_velocity.x
	carry_side = _player._shoulder_blend
	transform = PRONE if crawling else Transform3D.IDENTITY
	_shoot_left = maxf(0.0, _shoot_left - delta)
	if crawling or reviving or unarmed or _player.healing:
		_finish_reload()
	elif _reload_duration > 0.0:
		reload_progress = minf(1.0, reload_progress + delta / _reload_duration)
	if not visible:
		_posture = float(stance)
		_prone = 0.0
		_shot_age = 1.0
		_aim = 0.0
		_revive = 0.0
		_turn = 0.0
		_travel = Vector3.ZERO
		_kick = 0.0
		_hit = 0.0
		_throw = 1.0
		return
	view_pitch = asin(clampf(-_player.camera_rig.global_basis.z.y, -1.0, 1.0))
	var aiming := _player.weapons.ads_amount > 0.05 or _shoot_left > 0.0
	var motion := Vector3.ZERO if _player.frozen else _player.velocity * _player.global_basis
	animate(delta, motion, aiming and _reload_duration <= 0.0, 1.0)
	if _player.healing and not crawling and not reviving:
		_show_kit()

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
