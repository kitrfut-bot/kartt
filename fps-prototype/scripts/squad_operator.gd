extends "res://scripts/squad_mesh.gd"
## Cosmetic pose only. Perception, shot tests and hitboxes remain on the bot.

const TIPS := {&"rifle": 0.535, &"smg": 0.45, &"sniper": 0.708, &"pistol": 0.145}
var _phase := 0.0
var _stride := 0.0
var _travel := Vector3.ZERO
var _aim := 0.0
var _kick := 0.0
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

func fire() -> Vector3:
	_kick = 1.0
	return to_global(rig.get_bone_pose(prop) * Vector3(0, 0, -_tip))

func flinch() -> void:
	_hit = 1.0

func animate(dt: float, velocity: Vector3, attack: bool, windup := 0.0) -> void:
	_phase += dt * 1.75
	_hit = move_toward(_hit, 0.0, 5.0 * dt)
	_kick = move_toward(_kick, 0.0, 7.0 * dt)
	# Raise the hands and settle into a braced pose as the existing timer counts down.
	var ready := 0.54 + 0.46 * smoothstep(0.0, 0.85, windup) if attack else 0.0
	_aim = move_toward(_aim, ready, 4.5 * dt)
	_travel = _travel.lerp(Vector3(velocity.x, 0, velocity.z) / 4.8, 1.0 - exp(-12.0 * dt))
	var speed := _travel.length()
	_stride = fmod(_stride + dt * speed * 13.0, TAU)
	var breath := sin(_phase) * 0.006
	var sway := cos(_stride) * speed
	var bob := (absf(sin(_stride)) - 0.7) * speed * 0.066
	var torso := Transform3D(Basis.from_euler(Vector3(-0.078 - speed * 0.12 + _hit * 0.18,
			sway * 0.087 - 0.105 - _aim * 0.15, -0.046 * sway - 0.075 * _hit)),
			Vector3(sway * 0.032, 0.89 + bob + breath - 0.024 * _aim, 0))
	rig.set_bone_pose(_chest, torso)
	var head := Transform3D(Basis.from_euler(Vector3(breath - 0.077 * _aim + _hit * 0.21,
			sin(_phase * 0.77) * 0.11 * (1.0 - _aim), -0.035 * sway + 0.087 * _aim)),
			torso * Vector3(0.012 * _aim, 0.729, -0.027 - 0.034 * _aim))
	rig.set_bone_pose(_head, head)
	rig.set_bone_pose(hat, head)

	var carry := Vector3(-0.48 + breath, 1.02, 0.105)
	var raised := Vector3(-0.018 + _kick * 0.095, 0, 0)
	var grip := Vector3(0.055, 0.324, -0.353).lerp(Vector3(-0.01, 0.653, -0.291), _aim)
	if _pistol:
		grip = Vector3(0.025, 0.34, -0.355).lerp(Vector3(-0.096, 0.619, -0.469), _aim)
	var item := Transform3D(Basis.from_euler(carry.lerp(raised, _aim)), torso * grip)
	item.origin += item.basis.z * _kick * 0.046
	rig.set_bone_pose(prop, item)
	for i in 2:
		var side := 2.0 * i - 1.0
		var shoulder := torso * Vector3(side * 0.214, 0.492 + 0.028 * _aim, 0)
		var hold := Vector3(0, -0.048, -0.222 if i == 0 else 0.018)
		if _pistol and i == 0:
			hold = Vector3(-0.023, -0.069, -0.034)
		var hand := item.translated_local(hold)
		var elbow := _bend(shoulder, hand.origin, Vector3(side * 0.54, -1, 0.41), 0.31)
		_limb(_arms[i * 3], shoulder, elbow, 0.308)
		_limb(_arms[i * 3 + 1], elbow, hand.origin, 0.297)
		rig.set_bone_pose(_arms[i * 3 + 2], hand)

		var swing := sin(_stride) * side
		var lift := maxf(0.0, cos(_stride) * side) * speed
		var ankle := Vector3(side * 0.16, 0.104 + 0.185 * lift, side * 0.071)
		ankle += _travel * (0.316 * swing)
		var hip := torso * Vector3(side * 0.108, -0.034, 0)
		var knee := _bend(hip, ankle, Vector3(side * 0.24, 0, -1), 0.389)
		_limb(_legs[i * 3], hip, knee, 0.386)
		_limb(_legs[i * 3 + 1], knee, ankle, 0.366)
		rig.set_bone_pose(_legs[i * 3 + 2], Transform3D(Basis.from_euler(Vector3(
				-0.51 * lift, -side * 0.158, 0)), ankle))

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
