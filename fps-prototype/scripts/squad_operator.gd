extends "res://scripts/squad_mesh.gd"
## Cosmetic poses only. The actor retains all collision and simulation state.

const TIPS := {&"rifle": 0.535, &"smg": 0.45, &"sniper": 0.708, &"pistol": 0.145}
var crawling := false
var reviving := false
var stance := 0
var lean_amount := 0.0
var vault_progress := 0.0
var unarmed := false
var heal_progress := 0.0
var turn_rate := 0.0
var carry_side := 0.0
var reload_progress := 0.0
var view_pitch := 0.0
var _posture := 0.0
var _prone := 0.0
var _vault := 0.0
var _turn := 0.0
var _revive := 0.0
var _throw := 1.0
var _phase := 0.0
var _stride := 0.0
var _travel := Vector3.ZERO
var _aim := 0.0
var _kick := 0.0
var _shot_age := 1.0
var _hit := 0.0
var _pistol: bool
var _tip: float
var _chest: int
var _head: int
var _arms: Array[int] = []
var _legs: Array[int] = []

func _init(team := 0, weapon := &"rifle", slot := 0) -> void:
	super(team, weapon, slot)
	_phase = slot * 1.75
	_stride = slot * 0.8
	_tip = TIPS.get(weapon, 0.535)
	_pistol = weapon == &"pistol"
	_chest = rig.find_bone(&"Chest")
	_head = rig.find_bone(&"Head")
	for side in ["L", "R"]:
		for part in ["Arm", "Forearm", "Hand"]:
			_arms.append(rig.find_bone(part + side))
		for part in ["Thigh", "Shin", "Boot"]:
			_legs.append(rig.find_bone(part + side))
	animate(0.0, Vector3.ZERO, false)

func equip(weapon: StringName, level := 0) -> void:
	if _kind == weapon and _evo_level == level:
		return
	select_prop(weapon, level)
	_shot_age = 1.0
	_tip = TIPS.get(weapon, 0.535)
	_pistol = weapon == &"pistol"
	if _shotgun:
		# A network shot may arrive in the same update as the model swap.
		animate(0.0, Vector3.ZERO, false)

func throw_item() -> void:
	_throw = 0.0

func fire() -> Vector3:
	_kick = 1.0
	_shot_age = 0.0
	if _shotgun:
		return _shotgun.to_global(Art.tip(_kind))
	return to_global(rig.get_bone_pose(prop) * Vector3(0, 0, -_tip))

func flinch() -> void:
	_hit = 1.0

func animate(dt: float, velocity: Vector3, attack: bool, windup := 0.0) -> void:
	_phase += dt * 1.75
	_shot_age += dt
	_hit = move_toward(_hit, 0.0, 5.0 * dt)
	_kick = move_toward(_kick, 0.0, 7.0 * dt)
	_throw = minf(1.0, _throw + dt / 0.52)
	_revive = move_toward(_revive, 1.0 if reviving else 0.0, dt * 5.0)
	var response := 1.0 - exp(-14.0 * dt)
	_turn = lerpf(_turn, clampf(turn_rate * 0.2, -1.0, 1.0), response)
	_travel = _travel.lerp((Vector3(velocity.x, 0, velocity.z) / 4.4).limit_length(1.55), response)
	var speed := _travel.length()
	var breath := sin(_phase) * 0.006
	if crawling:
		_posture = 0.0
		_prone = 0.0
		_vault = 0.0
		_stride = fmod(_stride + dt * speed * 21.0, TAU)
		_aim = 0.0
		_crawl_pose(breath, minf(1.0, speed * 4.0))
		return
	var pace := minf(speed, 1.0)
	var sprint := smoothstep(1.0, 1.5, speed)
	var pivot := _turn * (1.0 - pace)
	var cadence := lerpf(11.4, 14.6, sprint) * sqrt(pace) + 8.0 * absf(pivot)
	_stride = fmod(_stride + dt * cadence, TAU)
	var treating := heal_progress > 0.0 and not reviving
	var wrap := TAU * 3.0 * heal_progress
	var tend := smoothstep(0.0, 0.10, heal_progress) * (1.0 - smoothstep(0.90, 1.0, heal_progress)) if treating else 0.0
	# Raise the hands and settle into a braced pose as the existing timer counts down.
	var ready := 0.54 + 0.46 * smoothstep(0.0, 0.85, windup) if attack else 0.0
	if _kind == &"m590" and reload_progress > 0.0:
		ready = 1.0
	if reviving or unarmed or treating:
		ready = 0.0
	_aim = move_toward(_aim, ready, 4.5 * dt)
	var sway := cos(_stride) * (pace + 0.35 * absf(pivot))
	var bob := -0.5 * (1.0 + cos(2.0 * _stride)) * pace * (0.056 + 0.035 * sprint)
	var strafe := clampf(_travel.x, -1.0, 1.0)
	var twist := -sin(_stride) * pace * (0.12 + 0.08 * sprint) + 0.24 * _turn - 0.29 * strafe
	var lean := -0.08 + 0.095 * _travel.z - 0.14 * sprint + 0.18 * _hit
	var torso := Transform3D(Basis.from_euler(Vector3(lean - tend * 0.22,
			-0.105 - 0.15 * _aim + twist * (1.0 - 0.7 * _aim) - 0.36 * tend,
			-0.058 * sway - 0.125 * strafe - 0.075 * _hit - 0.08 * _turn)),
			Vector3(0.032 * sway, 0.87 + bob + breath - 0.03 * _aim - 0.10 * tend, 0))
	if stance != 0 or _posture > 0.0 or lean_amount != 0.0 or vault_progress > 0.0 or _vault > 0.0:
		torso = _movement_pose(torso, dt, breath, sway)
	if _revive > 0.0:
		torso.origin.y -= _revive * (0.40 + 0.023 * sin(_phase * 4.0))
		torso.basis = torso.basis.rotated(Vector3.RIGHT, -0.49 * _revive)
	rig.set_bone_pose(_chest, torso)
	var pitch := lerpf(view_pitch * 0.65, -0.52, _revive)
	pitch = lerpf(pitch, -0.64 + 0.09 * sin(wrap), tend)
	var head := Transform3D(Basis.from_euler(Vector3(pitch + breath - 0.077 * _aim + _hit * 0.21,
			sin(_phase * 0.77) * 0.08 * (1.0 - _aim) - 0.10 * _turn - 0.48 * tend, -0.035 * sway + 0.087 * _aim)),
			torso * Vector3(0.012 * _aim, 0.729, -0.027 - 0.034 * _aim))
	if lean_amount != 0.0 and not reviving:
		head.basis = head.basis.rotated(Vector3.FORWARD, deg_to_rad(Player.CONFIG.lean_degrees) * lean_amount)
	rig.set_bone_pose(_head, head)
	rig.set_bone_pose(hat, head)

	var carry := Vector3(-0.42 + breath - 0.32 * sprint, 0.49 + twist, 0.105 + 0.15 * sprint)
	var raised := Vector3(view_pitch - 0.018 + _kick * 0.095, 0, 0)
	var grip := Vector3(0.134, 0.324, -0.353)
	# Open the low-ready pose toward the local camera, leaving the sights and bots unchanged.
	if carry_side != 0.0 and not _pistol:
		var exposed := absf(carry_side)
		carry.y = lerpf(carry.y, 0.20 + 0.42 * twist, exposed) - 0.89 * carry_side
		grip = grip.lerp(Vector3(0.025 + 0.1 * carry_side, 0.36, -0.27), exposed)
	grip = grip.lerp(Vector3(-0.01, 0.653, -0.291), _aim)
	if _pistol:
		grip = Vector3(0.025, 0.34, -0.355).lerp(Vector3(-0.096, 0.619, -0.469), _aim)
	grip += Vector3(0.04, -0.09, 0.04) * sprint * (1.0 - _aim)
	# In prone, work in an upright frame at the shoulders instead of pointing the hands into the floor.
	var upper := torso
	if _prone > 0.0:
		upper.basis = torso.basis.slerp(Basis.IDENTITY, _prone)
		upper.origin += (torso.basis.y - upper.basis.y) * 0.5
		carry = carry.lerp(Vector3(-0.06 + breath, 0.08, 0.1), _prone)
		grip = grip.lerp(Vector3(0.11, 0.38 + 0.09 * _aim, -0.36), _prone)
	var reload_weight := smoothstep(0.0, 0.21, reload_progress) * (1.0 - smoothstep(0.75, 1.0, reload_progress))
	if _kind == &"m590":
		reload_weight *= 0.58
	carry = carry.lerp(Vector3(0.28, 0.48, 0.65), reload_weight)
	grip = grip.lerp(Vector3(0.1, 0.44, -0.36), reload_weight)
	var item := Transform3D(Basis.from_euler(carry.lerp(raised, _aim)), upper * grip)
	item.origin += item.basis.z * _kick * 0.046
	var motion := Transform3D.IDENTITY
	if _revive > 0.5 or unarmed or treating:
		_hide_prop(torso.origin)
	elif _shotgun:
		if _evo_level > 0:
			Settings.Evo.recharge(_shotgun, reload_progress)
		if Art.has_action(_kind):
			var cycle := Art.action_weight(_kind, _shot_age, reload_progress)
			item.basis = item.basis.rotated(item.basis.x, cycle * (0.17 if _kind == &"m1887" else -0.09))
			motion = Art.pose_action(_shotgun, _kind, cycle)
		_shotgun.transform = item.translated_local(PROP_ORIGIN).scaled_local(Vector3.ONE * PROP_SCALE)
		_shotgun.show()
	else:
		rig.set_bone_pose(prop, item)
	for i in 2:
		var side := 2.0 * i - 1.0
		var shoulder := torso * Vector3(side * 0.214, 0.492 + 0.028 * _aim, 0)
		var hold := Vector3(0, -0.048, -0.222 if i == 0 else 0.018)
		if _pistol and i == 0:
			hold = Vector3(-0.023, -0.069, -0.034)
		var hand := item.translated_local(hold)
		var moving_hand := 0 if _kind == &"m590" else 1
		if _shotgun and _shotgun.visible and i == moving_hand:
			var contact := (hold - PROP_ORIGIN) / PROP_SCALE
			hand.origin = _shotgun.transform * (motion * contact)
			hand.basis = item.basis * motion.basis
		if unarmed or treating:
			var guard := Vector3(side * 0.16, 0.50 + side * 0.035 + breath, -0.38 + side * 0.06)
			var pump := side * sin(_stride) * (-1.0 if _travel.z > 0.0 else 1.0)
			var swing := Vector3(side * 0.26, 0.26 - pump * 0.11, -0.16 + pump * (0.25 + sprint * 0.12))
			var fist := guard.lerp(swing, pace)
			if treating:
				# Raise the right forearm and wind a dressing with the other hand.
				var wrap_hand := Vector3(0.19, 0.37 + 0.075 * sin(wrap), -0.33 + 0.065 * cos(wrap))
				var forearm := Vector3(0.22, 0.56 + 0.035 * cos(wrap), -0.36)
				fist = fist.lerp(wrap_hand if i == 0 else forearm, tend)
			hand = upper.translated_local(fist).rotated_local(Vector3.RIGHT, 0.75 - 0.6 * pump * pace)
		if i == 0:
			if _vault > 0.0 and not (attack or treating or reload_progress > 0.0 or _throw < 1.0):
				hand.origin = hand.origin.lerp(torso.origin + Vector3(-0.29, -0.08, -0.36), _vault)
			if _kind != &"m590" and reload_weight > 0.0:
				var reach := sin(reload_progress * PI) * reload_weight
				var belt := Vector3(-0.13, 0.97, -0.25)
				if _posture > 0.0 or lean_amount != 0.0:
					belt = upper * Vector3(-0.13, 0.17, -0.25)
				hand.origin = hand.origin.lerp(belt, reach)
			if _throw < 1.0:
				var arc := smoothstep(0.15, 0.72, _throw) * 2.7
				var toss := shoulder + Vector3(-0.12, cos(arc), -sin(arc)) * 0.55
				var weight := smoothstep(0.0, 0.16, _throw) * (1.0 - smoothstep(0.7, 1.0, _throw))
				hand.origin = hand.origin.lerp(toss, weight)
		hand.origin = hand.origin.lerp(Vector3(side * 0.13, 0.49 + side * breath * 6.0, -0.59), _revive)
		_arm(i, shoulder, hand, Vector3(side * 0.54, -1, 0.41))

		_step(i, side, torso, pace, sprint, strafe, pivot)

func _movement_pose(torso: Transform3D, dt: float, breath: float, sway: float) -> Transform3D:
	# Pass through the crouch on the way down and back up.
	_posture = move_toward(_posture, float(stance) if not reviving else 0.0, dt * 7.0)
	var crouch := smoothstep(0.0, 1.0, _posture) * (1.0 - _revive)
	_prone = smoothstep(1.0, 2.0, _posture) * (1.0 - _revive)
	_vault = sin(PI * vault_progress) if vault_progress > 0.0 and not reviving else 0.0
	if crouch > 0.0:
		torso.origin += Vector3(0, Player.CONFIG.eyes.y - Player.CONFIG.eyes.x + 0.08, 0.20) * crouch
		torso.basis = torso.basis.rotated(Vector3.RIGHT, -0.28 * crouch)
	if _prone > 0.0:
		var flat := Basis.from_euler(Vector3(-1.10 + breath, -0.11 * sway, 0.0))
		var hips := Player.pose_offset(Player.Stance.PRONE, 0.0, true) - flat * Vector3(0, 0.729, -0.027)
		hips += Vector3(0.045 * sway, breath, 0)
		torso = torso.interpolate_with(Transform3D(flat, hips), _prone)
	if _vault > 0.0:
		torso.origin.y -= 0.12 * _vault
		torso.basis = torso.basis.rotated(Vector3.RIGHT, -0.45 * _vault)
	if lean_amount != 0.0 and not reviving:
		var upright := torso.basis.y
		torso.basis = torso.basis.rotated(Vector3.FORWARD, deg_to_rad(Player.CONFIG.lean_degrees) * 2.0 * lean_amount)
		torso.origin += (upright - torso.basis.y) * 0.729
		torso.origin.x += Player.CONFIG.lean_distance * lean_amount
	return torso

func _step(i: int, side: float, torso: Transform3D, pace: float, sprint: float, strafe: float, pivot: float) -> void:
	var swing := sin(_stride) * side
	var lift := maxf(0.0, cos(_stride) * side) * (pace + 0.5 * absf(pivot))
	var yaw := -0.58 * strafe + 0.42 * pivot
	var ankle := Vector3(side * 0.16, 0.104 + (0.18 + 0.12 * sprint) * lift, side * 0.071)
	# Shift the leading foot out on a strafe without crossing the trailing leg.
	ankle.x += strafe * swing * (0.24 if strafe * swing * side > 0.0 else 0.095)
	ankle.z += _travel.z * (0.33 - 0.04 * sprint) * swing + 0.105 * sprint * lift
	ankle = ankle.rotated(Vector3.UP, 0.16 * pivot + 0.35 * pivot * lift)
	var angles := Vector3(-(0.55 + 0.48 * sprint) * lift, yaw - side * 0.158, 0)
	var pole := Vector3(side * 0.24, 0, -1).rotated(Vector3.UP, yaw)
	if _posture > 0.0:
		var low := minf(1.0, _posture)
		ankle.x += side * 0.05 * low
		ankle.z = lerpf(ankle.z, ankle.z * 0.62 + side * 0.055, low)
		pole += Vector3(side * 0.28, 0.45, 0) * low
	if _vault > 0.0:
		var tuck := Vector3(side * 0.21, 0.45 - side * 0.12, 0.28 * side + 0.19 * cos(PI * vault_progress))
		ankle = ankle.lerp(tuck, _vault)
		angles.x -= 0.65 * _vault
		pole.y += 0.75 * _vault
	if _revive > 0.0:
		var foot := Vector3(-0.18, 0.104, -0.44) if i == 0 else Vector3(0.18, 0.104, 0.36)
		ankle = ankle.lerp(foot, _revive)
	var hip := torso.origin + Vector3(side * 0.108, -0.034, 0).rotated(Vector3.UP, yaw + 0.12 * sin(_stride) * pace)
	var knee := _bend(hip, ankle, pole, 0.389)
	if _prone > 0.0:
		var step := (_travel * 3.5).limit_length() * swing
		var knee_out := side * (0.25 - 0.10 * step.z) + 0.09 * step.x
		knee = knee.lerp(Vector3(knee_out, 0.13, hip.z + 0.33 + 0.05 * step.z), _prone)
		ankle = ankle.lerp(Vector3(side * 0.23 + 0.12 * step.x, 0.22 + 0.10 * lift, hip.z + 0.70 + 0.11 * step.z), _prone)
		angles = angles.lerp(Vector3(-1.1, -side * 0.19, 0), _prone)
	if i == 1:
		knee = knee.lerp(Vector3(0.16, 0.105, 0.0), _revive)
	_leg(i, hip, knee, ankle, angles)

# The downed model is already tilted by its actor; negative local Z reaches the ground.
func _crawl_pose(breath: float, speed: float) -> void:
	var sway := sin(_stride) * speed
	var torso := Transform3D(Basis(Vector3.BACK, 0.065 * sway), Vector3(0, 0.89, breath - 0.06))
	var head := Transform3D(Basis(Vector3.RIGHT, 0.86), torso * Vector3(0, 0.72, 0.06))
	rig.set_bone_pose(_chest, torso)
	rig.set_bone_pose(_head, head)
	rig.set_bone_pose(hat, head)
	_hide_prop(torso.origin)
	for i in 2:
		var side := 2.0 * i - 1.0
		var step := side * sway
		var lift := cos(_stride) * side * speed * 0.11
		var hand := Transform3D(Basis(Vector3.RIGHT, 1.35),
				Vector3(side * 0.28, 1.45 + 0.21 * step, -0.49 + maxf(lift, 0.0)))
		_arm(i, torso * Vector3(side * 0.21, 0.49, 0), hand, Vector3(side, -1, 0))
		var knee := Vector3(side * 0.22, 0.55 - 0.1 * step, -0.32 + maxf(-lift, 0.0))
		var ankle := Vector3(side * 0.16, 0.22 - 0.12 * step, -0.15)
		_leg(i, torso * Vector3(side * 0.108, 0, 0), knee, ankle, Vector3(-0.48, 0, 0))

func _hide_prop(center: Vector3) -> void:
	if _shotgun:
		_shotgun.hide()
		return
	rig.set_bone_pose(prop, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), center))

func _arm(i: int, shoulder: Vector3, hand: Transform3D, pole: Vector3) -> void:
	var elbow := _bend(shoulder, hand.origin, pole, 0.31)
	_limb(_arms[i * 3], shoulder, elbow, 0.308)
	_limb(_arms[i * 3 + 1], elbow, hand.origin, 0.297)
	rig.set_bone_pose(_arms[i * 3 + 2], hand)

func _leg(i: int, hip: Vector3, knee: Vector3, ankle: Vector3, angles: Vector3) -> void:
	_limb(_legs[i * 3], hip, knee, 0.386)
	_limb(_legs[i * 3 + 1], knee, ankle, 0.366)
	rig.set_bone_pose(_legs[i * 3 + 2], Transform3D(Basis.from_euler(angles), ankle))

# The pole picks the plane of the bend; keep limb lengths stable throughout a stride.
func _bend(start: Vector3, end: Vector3, pole: Vector3, length: float) -> Vector3:
	var axis := end - start
	var radius := sqrt(maxf(0.0, length * length - 0.25 * axis.length_squared()))
	return (start + end) * 0.5 + pole.slide(axis.normalized()).normalized() * radius

func _limb(index: int, start: Vector3, end: Vector3, rest_length: float) -> void:
	var axis := start - end
	var basis := Basis(Quaternion(Vector3.UP, axis.normalized()))
	basis.y = axis / rest_length
	rig.set_bone_pose(index, Transform3D(basis, start))
