class_name Player
extends Combatant
## The yaw pivot follows the interpolated body position, never its rotation.

signal health_changed(current: float, maximum: float)
signal damaged(amount: float, from_position: Vector3)
signal died(killer: Combatant)
signal armor_changed(current: float, maximum: float)

enum Stance { STAND, CROUCH, PRONE }

const STANCE_HEIGHT := [1.8, 1.30, 0.80]
const VAULT_HEIGHT := 1.10
const HEAL_TIME := 3.0

# Camera configuration. The existing settings menu can override the default FOV.
const DEFAULT_FOV := 90.0
const MIN_PITCH := deg_to_rad(-60.0)
const MAX_PITCH := deg_to_rad(70.0)
const MAX_PUNCH := deg_to_rad(9.0)

@export_group("Look")
@export var touch_sensitivity := 3.4          ## radians per viewport height
@export var mouse_sensitivity := 0.0022      ## radians per pixel
@export var stick_look_speed := 3.4          ## radians per second at full deflection
@export var stick_curve := 1.6               ## >1 gives finer aim near the stick centre
@export var invert_y := false

@export_group("Camera")
@export var shoulder_offset := Vector3(0.72, 0.16, 1.76)
@export var ads_offset := Vector3(0.50, 0.08, 1.22)
@export var swap_lift := 0.30
@export var swap_duration := 0.20
@export var sprint_extension := 0.32
@export var follow_rate := 18.0
@export var arm_return_rate := 14.0
@export var ads_fov := 60.0
@export var fov_rate := 12.0
@export var sprint_fov_bonus := Vector2(3.5, 5.0)  ## third / first person
@export var eye_height := 1.62
@export var head_bob := true
@export_range(0.0, 1.0) var shake_strength := 1.0   ## accessibility: 0 turns camera shake off

@export_group("Movement")
@export var walk_speed := 4.4
@export var sprint_speed := 6.8
@export var ads_speed_mult := 0.6
@export var crouch_speed := 2.45
@export var prone_speed := 1.3
@export var ground_accel := 46.0
@export var ground_decel := 30.0
@export var air_accel := 14.0
@export var gravity := 24.0
@export var jump_velocity := 7.6
@export var coyote_time := 0.10
@export var jump_buffer_time := 0.12

var base_fov: float:
	get: return Settings.fov

var network_driven := false
var replica := false
var command: Dictionary = {}
var third_person := false
var shoulder_side := 1.0
var shoulder_blocked := false
var _prefer_third := false
var _match_third := true
var _spectate_third := false
var _shoulder_blend := 1.0
var _boom_length := 0.0
var _shoulder_clearance := 1.0
var _sprint_blend := 0.0
var _camera_sweep := PhysicsShapeQueryParameters3D.new()
var _camera_sphere := SphereShape3D.new()
var _hidden_teammate: Node3D
var _assist := preload("res://scripts/aim_help.gd").new()

var max_armor := Catalog.ARMOR_POINTS
var medkits := 1
var heal_progress := 0.0:
	set(value):
		var starting := heal_progress == 0.0 and value > 0.0
		heal_progress = value
		if starting:
			weapons.interrupt()
var healing: bool:
	get: return heal_progress > 0.0
var field_gear: FieldGear
var dead := false
var spectate_target: Node3D = null           ## while dead, the camera rides along with this teammate
var sprinting := false
var trauma := 0.0
var look_velocity := Vector2.ZERO            ## smoothed (yaw right, pitch down) in rad/s, for viewmodel sway

var stance := Stance.STAND
var lean := 0.0
var _lean_offset := Vector3.ZERO
var _follow_pos := Vector3.ZERO
var _orbit := Vector2.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _punch := Vector2.ZERO                   ## x = pitch, y = yaw; recoil climb in radians
var _punch_delay := 0.0
var _look_accum := Vector2.ZERO
var _coyote := 0.0
var _jump_buffer := 0.0
var _was_on_floor := true
var _bob_t := 0.0
var _land_dip := 0.0
var _step_dist := 0.0
var _shake_t := 0.0

@onready var _collider: CollisionShape3D = $CollisionShape3D
@onready var yaw_pivot: Node3D = $YawPivot
@onready var pitch_pivot: Node3D = $YawPivot/PitchPivot
@onready var camera_rig: Node3D = $YawPivot/PitchPivot/CameraRig
@onready var camera: Camera3D = $YawPivot/PitchPivot/CameraRig/Camera3D
@onready var weapons: WeaponController = $YawPivot/PitchPivot/CameraRig/Camera3D/Weapons

func _ready() -> void:
	_apply_preferences()
	Settings.controls_changed.connect(_apply_preferences)
	add_to_group("combatants")
	if not network_driven:
		team = TEAM_BLUE
	health = max_health
	yaw_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.fov = base_fov
	_yaw = rotation.y
	_camera_sweep.collision_mask = 1
	_camera_sweep.shape = _camera_sphere
	configure_view()
	health_changed.emit(health, max_health)

func configure_view() -> void:
	# Only the local match camera needs an offset. Server inputs already contain the aim ray.
	var free_view := rules.camera_mode == 0 and in_match and _match_third
	_prefer_third = not network_driven and (rules.camera_mode == 2 or free_view)
	shoulder_side = 1.0
	_shoulder_blend = shoulder_side
	_update_camera(0.0)

func is_alive() -> bool:
	return not dead

## Fresh round: full health, no armor, pistol only, frozen until the round goes live.
func reset_for_round(pos: Vector3, yaw: float) -> void:
	dead = false
	medkits = 1
	heal_progress = 0.0
	_clear_knock()
	_jump_buffer = 0.0
	sprinting = false
	health = max_health
	armor = 0.0
	frozen = true
	spectate_target = null
	trauma = 0.0
	weapons.set_loadout(null)
	teleport(pos, yaw)
	health_changed.emit(health, max_health)
	armor_changed.emit(armor, max_armor)

func add_armor(points: float) -> void:
	armor = minf(armor + points, max_armor)
	armor_changed.emit(armor, max_armor)

## Place the player and snap the camera there (no interpolation slide).
func teleport(pos: Vector3, yaw: float) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	_set_stance(Stance.STAND)
	_yaw = yaw
	_pitch = 0.0
	_orbit = Vector2.ZERO
	lean = 0.0
	_lean_offset = Vector3.ZERO
	_punch = Vector2.ZERO
	rotation.y = yaw
	reset_physics_interpolation()
	_update_camera(0.0)

# ------------------------------------------------------------------ input and look

func _unhandled_input(event: InputEvent) -> void:
	if dead or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		# screen_relative is unscaled by the stretch settings, so sensitivity doesn't change
		# with window size (camera-systems skill).
		var m := event as InputEventMouseMotion
		_apply_look(m.screen_relative * mouse_sensitivity * Settings.sensitivity * weapons.sensitivity_scale())

## Look input from the touch layer, already converted to radians (finger travel / screen height).
func touch_look(radians: Vector2) -> void:
	if not dead:
		_apply_look(radians * weapons.sensitivity_scale(), true)

func _engaged() -> bool:
	return weapons.is_aiming() or weapons.is_fire_held() or pressed("fire")

func free_looking() -> bool:
	return held("free_look") and not _engaged() and not dead

func _apply_look(d: Vector2, assisted := false) -> void:
	var orbiting := free_looking()
	if assisted and not orbiting and not d.is_zero_approx():
		d = _assist.adjust(self, d)
	if invert_y:
		d.y *= -1.0
	if orbiting:
		_orbit.x = wrapf(_orbit.x - d.x, -PI, PI)
		_orbit.y = clampf(_orbit.y - d.y, MIN_PITCH - _pitch, MAX_PITCH - _pitch)
		return
	_yaw = wrapf(_yaw - d.x, -PI, PI)
	_pitch = clampf(_pitch - d.y, MIN_PITCH, MAX_PITCH)
	_look_accum += d

func _update_orbit(delta: float) -> void:
	if _orbit.is_zero_approx() or free_looking():
		return
	if _engaged():
		# A shot or ADS takes over the current sight line, not the pre-orbit heading.
		_yaw = wrapf(_yaw + _orbit.x, -PI, PI)
		_pitch = clampf(_pitch + _orbit.y, MIN_PITCH, MAX_PITCH)
		_orbit = Vector2.ZERO
	else:
		_orbit = _orbit.lerp(Vector2.ZERO, 1.0 - exp(-16.0 * delta))

func _process(delta: float) -> void:
	if rules.camera_mode == 0 and Input.is_action_just_pressed("view_toggle"):
		if dead:
			_spectate_third = not _spectate_third
		else:
			_prefer_third = not _prefer_third
			_match_third = _prefer_third
	if third_person and Input.is_action_just_pressed("shoulder"):
		shoulder_side *= -1.0
	if not dead:
		var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		if stick != Vector2.ZERO:
			stick = stick.normalized() * pow(stick.length(), stick_curve)
			_apply_look(stick * stick_look_speed * Settings.sensitivity * delta * weapons.sensitivity_scale(), true)
	look_velocity = look_velocity.lerp(_look_accum / maxf(delta, 0.0001), 1.0 - exp(-20.0 * delta))
	_look_accum = Vector2.ZERO
	_update_orbit(delta)
	_update_punch(delta)
	trauma = maxf(trauma - 1.5 * delta, 0.0)
	_land_dip = lerpf(_land_dip, 0.0, 1.0 - exp(-9.0 * delta))
	_update_camera(delta)

# ------------------------------------------------------------------ recoil, shake, camera

## View climb from recoil. Real aim: the weapon fires along the climbed view, and it recovers
## by itself shortly after the last shot.
func add_punch(pitch_deg: float, yaw_deg: float) -> void:
	_punch.x = minf(_punch.x + deg_to_rad(pitch_deg), MAX_PUNCH)
	_punch.y += deg_to_rad(yaw_deg)
	_punch_delay = 0.09

func _update_punch(delta: float) -> void:
	if _punch_delay > 0.0:
		_punch_delay -= delta
		return
	_punch = _punch.lerp(Vector2.ZERO, 1.0 - exp(-7.0 * delta))

## Camera shake is visual only: it moves the Camera3D under the rig, never the aim.
func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)

func _safe_fraction(origin: Vector3, offset: Vector3) -> float:
	if offset.is_zero_approx():
		return 1.0
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + offset, 1)
	ray.hit_from_inside = true
	var hit := space.intersect_ray(ray)
	var safe := 1.0
	if not hit.is_empty():
		safe = maxf(0.0, origin.distance_to(hit.position) - _camera_sphere.radius) / offset.length()
	# The centre ray alone cannot protect the corners of the near plane at a glancing angle.
	_camera_sweep.transform = Transform3D(Basis.IDENTITY, origin)
	_camera_sweep.motion = offset
	return minf(safe, space.cast_motion(_camera_sweep)[0])

func _shoulder_position(delta: float) -> Vector3:
	_shoulder_blend = move_toward(_shoulder_blend, shoulder_side, 2.0 * delta / maxf(swap_duration, 0.001))
	var side := 2.0 * smoothstep(-1.0, 1.0, _shoulder_blend) - 1.0
	var aim := smoothstep(0.0, 1.0, weapons.ads_amount)
	var offset := shoulder_offset.lerp(ads_offset, aim)
	offset.z += sprint_extension * _sprint_blend * (1.0 - aim)
	var shoulder := Vector3(offset.x * side, offset.y + swap_lift * (1.0 - side * side), 0.0)
	var pivot := pitch_pivot.global_transform
	var ease := 1.0 - exp(-arm_return_rate * delta) if delta > 0.0 else 1.0

	# Sweep sideways, then back. Walls shorten only the obstructed axis; ease out, never through.
	var clearance := _safe_fraction(pivot.origin, pivot.basis * shoulder)
	_shoulder_clearance = minf(clearance, lerpf(_shoulder_clearance, clearance, ease))
	shoulder *= _shoulder_clearance
	var reach := offset.z * _safe_fraction(pivot * shoulder, pivot.basis.z * offset.z)
	_boom_length = minf(reach, lerpf(_boom_length, reach, ease))
	shoulder_blocked = _shoulder_clearance < 0.7 or (_boom_length < 0.4 and absf(shoulder.x) < 0.35)
	return shoulder + Vector3.BACK * _boom_length

func _eye_level() -> float:
	if knocked:
		return 0.62
	return eye_height - (STANCE_HEIGHT[Stance.STAND] - STANCE_HEIGHT[stance])

func aim_point(head: bool) -> Vector3:
	if knocked:
		return super.aim_point(head)
	var eye := Vector3.UP * _eye_level() + _lean_offset
	return global_position + (eye if head else eye * (1.15 / eye_height))

func _update_camera(delta: float) -> void:
	var scoped := is_standing() and weapons.scope_amount() > 0.6
	var spectating := dead and is_instance_valid(spectate_target)
	if not dead:
		_spectate_third = false
	third_person = _spectate_third if spectating and rules.camera_mode == 0 else _prefer_third and not scoped
	shoulder_blocked = false
	weapons.visible = is_standing() and not third_person and not scoped and not weapons.unarmed and not healing
	_sprint_blend = move_toward(_sprint_blend, 1.0 if sprinting else 0.0, delta * 5.0)
	var dip := _land_dip * (0.4 if third_person else 1.0)
	var size := camera.get_viewport().get_visible_rect().size
	var half_height := camera.near * tan(deg_to_rad(maxf(base_fov + maxf(sprint_fov_bonus.x, sprint_fov_bonus.y), camera.fov)) * 0.5)
	var radius := Vector3(half_height * size.aspect(), half_height, camera.near).length() + 0.05
	if not is_equal_approx(radius, _camera_sphere.radius):
		_camera_sphere.radius = radius
	var pos := get_global_transform_interpolated().origin + Vector3.UP * (_eye_level() - dip)
	if not knocked and not _lean_offset.is_zero_approx():
		# The rendered body can still be a tick behind the physics position at a corner.
		pos += _lean_offset * _safe_fraction(pos, _lean_offset)
	var pitch := clampf(_pitch + _orbit.y + _punch.x, MIN_PITCH, MAX_PITCH)
	var yaw := _yaw + _orbit.x + _punch.y
	if spectating:
		# Spectating: ride along with a living teammate's head, looking where they look.
		pos = spectate_target.get_global_transform_interpolated().origin + Vector3(0.0, 1.6, 0.0)
		yaw = spectate_target.rotation.y
		pitch = 0.0
	if delta > 0.0 and third_person and not spectating:
		var lag := (_follow_pos - pos).limit_length(0.45) * exp(-follow_rate * delta)
		pos += lag * _safe_fraction(pos, lag)
	_follow_pos = pos
	yaw_pivot.global_position = pos
	yaw_pivot.rotation.y = yaw
	pitch_pivot.rotation.x = pitch
	if third_person:
		camera_rig.position = _shoulder_position(delta)
	else:
		camera_rig.position = Vector3.ZERO
		_boom_length = shoulder_offset.z
		_shoulder_clearance = 1.0
	var hide_model: Node3D
	if spectating and (not third_person or shoulder_blocked):
		hide_model = spectate_target.get_node_or_null("Model")
	if is_instance_valid(_hidden_teammate) and _hidden_teammate != hide_model:
		_hidden_teammate.show()
	_hidden_teammate = hide_model
	if _hidden_teammate:
		_hidden_teammate.hide()

	var shake := trauma * trauma * shake_strength * (0.55 if third_person else 1.0)
	_shake_t += delta * 28.0
	var shake_offset := Vector3(sin(_shake_t * 2.3 + 1.0), sin(_shake_t * 1.7), 0.0)

	var hs := Vector2(velocity.x, velocity.z).length()
	var bob := Vector3.ZERO
	if head_bob and is_on_floor() and hs > 0.5 and not dead:
		_bob_t += hs * delta * 1.9
		var amp := (1.0 - weapons.ads_amount * 0.85) * clampf(hs / walk_speed, 0.0, 1.5)
		bob = Vector3(cos(_bob_t * 0.5) * 0.010, sin(_bob_t) * 0.014, 0.0) * amp * (0.28 if third_person else 1.0)
	camera.position = bob + shake_offset * 0.012 * shake

	var hip_fov := base_fov + _sprint_blend * (sprint_fov_bonus.x if third_person else sprint_fov_bonus.y)
	var zoom := weapons.current().ads_fov if weapons.current().scope else ads_fov
	var target_fov := lerpf(hip_fov, zoom, weapons.ads_amount)
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-fov_rate * delta))

# ------------------------------------------------------------------ movement

func held(action: String) -> bool:
	return command.get(action, false) if network_driven else Input.is_action_pressed(action)

func pressed(action: String) -> bool:
	return command.get("tap_" + action, false) if network_driven else Input.is_action_just_pressed(action)

func can_sprint() -> bool:
	return (stance == Stance.STAND and is_standing() and not frozen and not healing
			and not weapons.unarmed and revive_target == null)

func _set_stance(next: Stance) -> void:
	stance = next
	var capsule := _collider.shape as CapsuleShape3D
	capsule.height = STANCE_HEIGHT[stance]
	_collider.position.y = capsule.height * 0.5

func _try_stance(next: Stance) -> void:
	var rise: float = STANCE_HEIGHT[next] - STANCE_HEIGHT[stance]
	# Sweeping the current capsule upward tests exactly the extra space above its feet.
	if rise > 0.0 and test_move(global_transform, Vector3.UP * rise):
		return
	_set_stance(next)

func _update_stance() -> void:
	# Network matches have no stance or lean fields in their authoritative input frames.
	if replica or network_driven or not is_standing() or frozen or revive_target != null:
		return
	if pressed("crouch"):
		_try_stance(Stance.STAND if stance == Stance.CROUCH else Stance.CROUCH)
	elif pressed("prone"):
		_try_stance(Stance.STAND if stance == Stance.PRONE else Stance.PRONE)
	elif pressed("jump") and stance != Stance.STAND:
		_try_stance(Stance.STAND)

func _update_lean(delta: float) -> void:
	var target := 0.0
	if (not replica and not network_driven and is_standing() and not frozen
			and not sprinting and revive_target == null):
		target = Input.get_axis("lean_left", "lean_right")
	lean = move_toward(lean, target, 6.5 * delta)
	var offset := Vector3.RIGHT.rotated(Vector3.UP, _yaw) * lean * (0.2 if stance == Stance.PRONE else 0.4)
	var safe := _safe_fraction(global_position + Vector3.UP * _eye_level(), offset)
	lean *= safe
	_lean_offset = offset * safe

func _vault_lift(direction: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var start := global_position + Vector3.UP * 0.2
	var face := space.intersect_ray(PhysicsRayQueryParameters3D.create(start, start + direction * 0.65, 1))
	if face.is_empty() or direction.dot(face.normal) > -0.6:
		return 0.0
	var probe: Vector3 = face.position + direction * 0.10
	var ray := PhysicsRayQueryParameters3D.create(probe + Vector3.UP * VAULT_HEIGHT, probe, 1)
	ray.hit_from_inside = true
	var top := space.intersect_ray(ray)
	if top.is_empty() or top.normal.y < 0.75:
		return 0.0
	var height: float = top.position.y - global_position.y
	if height > VAULT_HEIGHT:
		return 0.0
	var lift := height + 0.18
	var rise := Vector3.UP * lift
	if test_move(global_transform, rise) or test_move(global_transform.translated(rise), direction * 1.1):
		return 0.0
	return sqrt(2.0 * gravity * lift)

func _physics_process(delta: float) -> void:
	if not replica:
		_tick_bleed(delta)
		if not frozen and is_standing() and held("revive"):
			var ally := revive_target if is_instance_valid(revive_target) else nearest_downed_ally()
			_tick_revive(ally, delta)
		else:
			_cancel_revive()
		_tick_medkit(delta)
	_update_stance()
	var engaged := _engaged()
	if engaged and not _orbit.is_zero_approx():
		_update_orbit(0.0)
	var input := Vector2.ZERO
	if not dead and not frozen and revive_target == null:
		input = command.move if network_driven else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish := Basis(Vector3.UP, _yaw) * Vector3(input.x, 0.0, input.y)

	var wants_sprint := input.y < -0.1 and held("sprint") and can_sprint()
	sprinting = wants_sprint and not engaged
	var speed := sprint_speed if sprinting else walk_speed
	if stance == Stance.CROUCH:
		speed = crouch_speed
	elif stance == Stance.PRONE:
		speed = prone_speed
	speed = CRAWL_SPEED if knocked else speed * lerpf(1.0, ads_speed_mult, weapons.ads_amount)
	if not knocked and not sprinting:
		speed *= 1.0 - 0.10 * absf(input.x) - 0.16 * maxf(input.y, 0.0)

	var on_floor := is_on_floor()
	var accel := ground_decel if wish.is_zero_approx() else ground_accel
	if not on_floor:
		accel = 2.0 if wish.is_zero_approx() else air_accel
	var horiz := Vector2(velocity.x, velocity.z).move_toward(Vector2(wish.x, wish.z) * speed, accel * delta)
	velocity.x = horiz.x
	velocity.z = horiz.y

	_coyote = coyote_time if on_floor else maxf(_coyote - delta, 0.0)
	if not is_standing() or stance != Stance.STAND or frozen or revive_target != null:
		_jump_buffer = 0.0
	elif pressed("jump"):
		_jump_buffer = jump_buffer_time
	else:
		_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	if not on_floor:
		velocity.y -= gravity * delta
	if _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = jump_velocity
		SFX.play(&"jump", -5.0)
		_jump_buffer = 0.0
		_coyote = 0.0
	elif on_floor and input.y < -0.5 and not engaged and can_sprint():
		var lift := _vault_lift(wish.normalized())
		if lift > 0.0:
			velocity.y = lift
			_coyote = 0.0

	if engaged and is_standing() and not frozen:
		rotation.y = _yaw + _punch.y
	elif not wish.is_zero_approx():
		rotation.y = lerp_angle(rotation.y, atan2(-wish.x, -wish.z), 1.0 - exp(-13.0 * delta))
	var vy_before := velocity.y
	move_and_slide()
	_update_lean(delta)

	if is_on_floor() and not _was_on_floor and vy_before < -5.0:
		_land_dip = clampf(-vy_before * 0.012, 0.03, 0.16)
		add_trauma(0.12)
		SFX.play(&"land", -4.0)
	_was_on_floor = is_on_floor()

	var hs := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hs > 1.0:
		_step_dist += hs * delta
		if _step_dist > (3.4 if sprinting else 2.4):
			_step_dist = 0.0
			play_step(-13.0)

# ------------------------------------------------------------------ health

func _tick_medkit(delta: float) -> void:
	if (frozen or not is_standing() or is_instance_valid(revive_target) or health >= max_health
			or medkits <= 0 or (is_instance_valid(field_gear) and field_gear.cooking)):
		heal_progress = 0.0
		return
	if not healing and not pressed("medkit"):
		return
	heal_progress = minf(1.0, heal_progress + delta / HEAL_TIME)
	if is_equal_approx(heal_progress, 1.0):
		heal_progress = 0.0
		medkits -= 1
		heal(max_health)

func _on_damage_received(amount: float, point: Vector3, _attacker: Combatant, down: bool) -> void:
	heal_progress = 0.0
	if down:
		sprinting = false
		weapons.visible = false
	armor_changed.emit(armor, max_armor)
	if health > 0.0:
		health_changed.emit(health, max_health)
	damaged.emit(amount, point)
	add_trauma(0.25 + amount * 0.012)
	SFX.play(&"player_hurt", -4.0)

func _on_revived() -> void:
	heal_progress = 0.0
	_update_camera(0.0)
	health_changed.emit(health, max_health)

func _die(_headshot: bool, killer: Combatant) -> void:
	heal_progress = 0.0
	dead = true
	weapons.visible = false
	health_changed.emit(health, max_health)
	died.emit(killer)

func heal(amount: float) -> void:
	if not is_standing():
		return
	health = minf(health + amount, max_health)
	health_changed.emit(health, max_health)

func _apply_preferences() -> void:
	shake_strength = Settings.shake
