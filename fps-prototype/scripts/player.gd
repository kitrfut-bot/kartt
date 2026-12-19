class_name Player
extends Combatant
## First/third-person controller. The body moves on the physics tick; the camera rig is a separate
## top-level node that follows the body's *interpolated* transform every rendered frame, so
## looking and moving stay smooth at any refresh rate (camera-systems skill).

signal health_changed(current: float, maximum: float)
signal damaged(amount: float, from_position: Vector3)
signal died(killer: Combatant)
signal armor_changed(current: float, maximum: float)

# Units: metres, seconds, degrees (look sensitivity is radians per input unit).
const CONFIG := {
	"fov": 90.0, "ads_fov": 60.0, "sprint_fov": 3.5, "fov_response": 12.0,
	"pitch_min": -60.0, "pitch_max": 70.0, "max_punch": 9.0,
	"shoulder": Vector3(0.72, 0.18, 1.80), "ads_offset": Vector3(0.50, 0.08, 1.18),
	"swap_speed": 7.5, "swap_lift": 0.30, "sprint_reach": 0.32,
	"follow": 18.0, "boom_recovery": 14.0, "camera_padding": 0.05, "look_return": 13.0,
	"mouse_sensitivity": 0.0022, "stick_speed": 3.4, "stick_curve": 1.6, "touch_sweep": 3.4,
	"walk_speed": 4.4, "sprint_speed": 6.8, "crouch_speed": 2.6, "prone_speed": 1.25,
	"ads_speed_mult": 0.6, "acceleration": 34.0, "sprint_acceleration": 55.0,
	"braking": 28.0, "air_accel": 14.0, "air_drag": 2.0, "turn_speed": 13.0,
	"gravity": 24.0, "jump_velocity": 7.6, "coyote_time": 0.10, "jump_buffer": 0.12,
	"heights": Vector3(1.80, 1.22, 0.80), "eyes": Vector3(1.62, 1.07, 0.51),
	"lean_distance": 0.32, "lean_degrees": 10.0, "lean_speed": 6.0,
	"vault_min": 0.24, "vault_max": 1.12, "vault_reach": 1.65, "vault_duration": 0.51,
	"vault_clearance": 0.08, "vault_retry": 0.18,
}
enum Stance { STAND, CROUCH, PRONE }
const MIN_PITCH := deg_to_rad(CONFIG.pitch_min)
const MAX_PITCH := deg_to_rad(CONFIG.pitch_max)
const MAX_PUNCH := deg_to_rad(CONFIG.max_punch)
const HEAL_TIME := 3.0

var mouse_sensitivity: float = CONFIG.mouse_sensitivity
var stick_look_speed: float = CONFIG.stick_speed
var walk_speed: float = CONFIG.walk_speed
var sprint_speed: float = CONFIG.sprint_speed
var base_fov: float = CONFIG.fov
var eye_height: float = CONFIG.eyes.x
@export var invert_y := false
@export var head_bob := true
@export_range(0.0, 1.0) var shake_strength := 1.0

var stance := Stance.STAND
var lean_amount := 0.0
var vault_progress := 0.0
var _vault_retry := 0.0
var _vault_from := Vector3.ZERO
var _vault_across := Vector3.ZERO
var _vault_rise := 0.0
var _vault_drop := 0.0
var _free_offset := Vector2.ZERO
var _follow_pos := Vector3.ZERO
var _clearance := PhysicsShapeQueryParameters3D.new()
var _ray := PhysicsRayQueryParameters3D.new()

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
@onready var camera_rig: Node3D = $CameraRig
@onready var camera: Camera3D = $CameraRig/Camera3D
@onready var weapons: WeaponController = $CameraRig/Camera3D/Weapons

func _ready() -> void:
	_apply_preferences()
	Settings.controls_changed.connect(_apply_preferences)
	add_to_group("combatants")
	if not network_driven:
		team = TEAM_BLUE
	health = max_health
	camera_rig.top_level = true
	camera_rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.fov = base_fov
	_yaw = rotation.y
	# Each network player needs its own capsule, not the scene's shared shape.
	_collider.shape = _collider.shape.duplicate()
	_clearance.shape = _collider.shape.duplicate()
	_clearance.collision_mask = collision_mask
	_clearance.exclude = [get_rid()]
	_ray.collision_mask = 1
	_ray.hit_from_inside = true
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
	_vault_retry = 0.0
	vault_progress = 0.0
	_free_offset = Vector2.ZERO
	lean_amount = 0.0
	_apply_stance(Stance.STAND)
	_yaw = yaw
	_pitch = 0.0
	_punch = Vector2.ZERO
	rotation.y = yaw
	reset_physics_interpolation()
	_update_camera(0.0)

# ------------------------------------------------------------------ input and look

func _unhandled_input(event: InputEvent) -> void:
	if dead or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		# screen_relative is unscaled by the stretch settings, so sensitivity doesn't change
		# with window size (camera-systems skill).
		var m := event as InputEventMouseMotion
		_apply_look(m.screen_relative * mouse_sensitivity * weapons.sensitivity_scale())

## Look input from the touch layer, already converted to radians (finger travel / screen height).
func touch_look(radians: Vector2) -> void:
	if not dead:
		_apply_look(radians * weapons.sensitivity_scale(), true)

func _looking_around() -> bool:
	return (not network_driven and is_standing() and held("free_look")
			and not weapons.is_aiming() and not weapons.is_fire_held() and not held("grenade"))

func _apply_look(d: Vector2, assisted := false) -> void:
	var sign_y := -1.0 if invert_y else 1.0
	if _looking_around():
		_free_offset.x = wrapf(_free_offset.x - d.x, -PI, PI)
		_free_offset.y = clampf(_free_offset.y - d.y * sign_y, MIN_PITCH - _pitch, MAX_PITCH - _pitch)
		return
	if assisted and not d.is_zero_approx():
		d = _assist.adjust(self, d)
	_yaw -= d.x
	_pitch = clampf(_pitch - d.y * sign_y, MIN_PITCH, MAX_PITCH)
	_look_accum += d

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
			stick = stick.normalized() * pow(stick.length(), CONFIG.stick_curve)
			_apply_look(stick * stick_look_speed * delta * weapons.sensitivity_scale(), true)
	look_velocity = look_velocity.lerp(_look_accum / maxf(delta, 0.0001), 1.0 - exp(-20.0 * delta))
	_look_accum = Vector2.ZERO
	if not _free_offset.is_zero_approx() and not _looking_around():
		if dead or weapons.is_aiming() or weapons.is_fire_held() or held("grenade"):
			_free_offset = Vector2.ZERO
		else:
			_free_offset *= exp(-CONFIG.look_return * delta)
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

func _shoulder_position(eye: Vector3, look: Basis, delta: float) -> Vector3:
	_shoulder_blend = move_toward(_shoulder_blend, shoulder_side, delta * 10.0)
	var side := 2.0 * smoothstep(-1.0, 1.0, _shoulder_blend) - 1.0
	var aim := smoothstep(0.0, 1.0, weapons.ads_amount)
	var reach := lerpf(SHOULDER_REACH + 0.32 * _sprint_blend, 1.22, aim)
	var offset := Vector3(lerpf(0.72, 0.50, aim) * side,
			lerpf(0.11, 0.06, aim) + 0.30 * (1.0 - side * side), reach)
	# Enclose the near-plane corners, including bob and shake on wide displays.
	var size := camera.get_viewport().get_visible_rect().size
	var half_height := camera.near * tan(deg_to_rad(maxf(base_fov + 5.0, camera.fov)) * 0.5)
	var radius := Vector3(half_height * size.aspect(), half_height, camera.near).length() + 0.05
	if not is_equal_approx(radius, _camera_sphere.radius):
		_camera_sphere.radius = radius
	_camera_sweep.transform = Transform3D(Basis.IDENTITY, eye)
	_camera_sweep.motion = look * offset
	var space := get_world_3d().direct_space_state
	var safe := space.cast_motion(_camera_sweep)[0]
	if safe < 1.0:
		# Against a rear wall keep the shoulder clear of the reticle, if the side is open.
		offset.z *= safe
		_camera_sweep.motion = look * offset
		if space.cast_motion(_camera_sweep)[0] < 1.0:
			offset.x *= safe
			offset.y *= safe
			shoulder_blocked = absf(offset.x) < 0.35
	# Retract instantly, then ease outward only along the swept, unobstructed segment.
	if delta > 0.0 and _boom_length < offset.z:
		offset *= lerpf(_boom_length / offset.z, 1.0, 1.0 - exp(-14.0 * delta))
	_boom_length = offset.z
	return eye + look * offset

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
	var pos := get_global_transform_interpolated().origin + Vector3.UP * ((0.62 if knocked else eye_height) - dip)
	var look := Basis.from_euler(Vector3(_pitch + _punch.x, _yaw + _punch.y, 0.0), EULER_ORDER_YXZ)
	if spectating:
		# Spectating: ride along with a living teammate's head, looking where they look.
		pos = spectate_target.get_global_transform_interpolated().origin + Vector3(0.0, 1.6, 0.0)
		look = Basis.from_euler(Vector3(0.0, spectate_target.rotation.y, 0.0), EULER_ORDER_YXZ)
	if third_person:
		pos = _shoulder_position(pos, look, delta)
	else:
		_boom_length = SHOULDER_REACH
	var hide_model: Node3D
	if spectating and (not third_person or shoulder_blocked):
		hide_model = spectate_target.get_node_or_null("Model")
	if is_instance_valid(_hidden_teammate) and _hidden_teammate != hide_model:
		_hidden_teammate.show()
	_hidden_teammate = hide_model
	if _hidden_teammate:
		_hidden_teammate.hide()
	camera_rig.global_transform = Transform3D(look, pos)

	var shake := trauma * trauma * shake_strength * (0.55 if third_person else 1.0)
	_shake_t += delta * 28.0
	var rot := Vector3(sin(_shake_t * 1.7), sin(_shake_t * 2.3 + 1.0), sin(_shake_t * 1.3 + 2.0))
	camera.rotation = Vector3(rot.x * 0.022, rot.y * 0.022, rot.z * 0.03) * shake

	var hs := Vector2(velocity.x, velocity.z).length()
	var bob := Vector3.ZERO
	if head_bob and is_on_floor() and hs > 0.5 and not dead:
		_bob_t += hs * delta * 1.9
		var amp := (1.0 - weapons.ads_amount * 0.85) * clampf(hs / walk_speed, 0.0, 1.5)
		bob = Vector3(cos(_bob_t * 0.5) * 0.010, sin(_bob_t) * 0.014, 0.0) * amp * (0.28 if third_person else 1.0)
	camera.position = bob + Vector3(rot.y, rot.x, 0.0) * 0.012 * shake

	var hip_fov := base_fov + _sprint_blend * (3.5 if third_person else 5.0)
	var target_fov := lerpf(hip_fov, weapons.current().ads_fov, weapons.ads_amount)
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-12.0 * delta))

# ------------------------------------------------------------------ movement

func held(action: String) -> bool:
	return command.get(action, false) if network_driven else Input.is_action_pressed(action)

func pressed(action: String) -> bool:
	return command.get("tap_" + action, false) if network_driven else Input.is_action_just_pressed(action)

func can_sprint() -> bool:
	return is_standing() and not frozen and not healing and not weapons.unarmed and revive_target == null

func _physics_process(delta: float) -> void:
	if not replica:
		_tick_bleed(delta)
		if not frozen and is_standing() and held("revive"):
			var ally := revive_target if is_instance_valid(revive_target) else nearest_downed_ally()
			_tick_revive(ally, delta)
		else:
			_cancel_revive()
		_tick_medkit(delta)
	var input := Vector2.ZERO
	if not dead and not frozen and revive_target == null:
		input = command.move if network_driven else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish := Basis(Vector3.UP, _yaw) * Vector3(input.x, 0.0, input.y)

	var wants_sprint := input.y < -0.1 and held("sprint") and can_sprint()
	sprinting = wants_sprint and not weapons.is_aiming() and not weapons.is_fire_held()
	var speed := sprint_speed if sprinting else walk_speed
	speed = CRAWL_SPEED if knocked else speed * lerpf(1.0, ads_speed_mult, weapons.ads_amount)
	if not knocked and not sprinting:
		speed *= 1.0 - 0.10 * absf(input.x) - 0.16 * maxf(input.y, 0.0)

	var on_floor := is_on_floor()
	var accel := ground_accel if on_floor else (air_accel if wish != Vector3.ZERO else 2.0)
	var horiz := Vector2(velocity.x, velocity.z).move_toward(Vector2(wish.x, wish.z) * speed, accel * delta)
	velocity.x = horiz.x
	velocity.z = horiz.y

	_coyote = coyote_time if on_floor else maxf(_coyote - delta, 0.0)
	if not is_standing() or frozen or revive_target != null:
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

	var vy_before := velocity.y
	rotation.y = _yaw
	move_and_slide()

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
	base_fov = Settings.fov
	shake_strength = Settings.shake
	mouse_sensitivity = CONFIG.mouse_sensitivity * Settings.sensitivity
	stick_look_speed = CONFIG.stick_speed * Settings.sensitivity
