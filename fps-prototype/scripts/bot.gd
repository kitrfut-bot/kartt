class_name Bot
extends Combatant
## Squad member AI (allies and enemies share this brain; only `team` differs), built in the layers
## the game-ai skill recommends:
##   perceive (sight cone + 2 rays, awareness meter, gunshot noise, being hit) -> target
##   decide   (small FSM with hysteresis; transitions are queued, never run inside enter/exit)
##   path     (NavigationAgent3D on a baked navmesh, repathed only when the goal moves)
##   steer    (desired velocity + separation from squadmates)
## Decisions read facts (can_see, target, _last_seen_pos); they never raycast themselves.

signal died(bot: Bot, headshot: bool, killer: Combatant)

enum State { PATROL, ALERT, CHASE, ATTACK, SEARCH, DEAD }

const Operator := preload("res://scripts/squad_operator.gd")
const SENSE_INTERVAL := 0.12            ## perception runs at ~8 Hz, not every frame
const GRAVITY := 24.0
## How each bought weapon plays for a bot: damage per shot, seconds between shots, telegraph
## time, preferred fight range, hit chance up close / far away, sound.
const PROFILES := {
	&"pistol": {"damage": 9.0, "cooldown": 0.55, "windup": 0.45, "engage": 14.0, "p_near": 0.70, "p_far": 0.20, "sfx": &"pistol"},
	&"smg": {"damage": 6.0, "cooldown": 0.22, "windup": 0.40, "engage": 12.0, "p_near": 0.65, "p_far": 0.15, "sfx": &"smg"},
	&"rifle": {"damage": 9.0, "cooldown": 0.42, "windup": 0.50, "engage": 18.0, "p_near": 0.75, "p_far": 0.25, "sfx": &"rifle"},
	&"m590": {"damage": 36.0, "cooldown": 0.95, "windup": 0.4, "engage": 10.0, "p_near": 0.65, "p_far": 0.04, "sfx": &"rifle"},
	&"m1887": {"damage": 45.0, "cooldown": 1.2, "windup": 0.5, "engage": 12.0, "p_near": 0.64, "p_far": 0.05, "sfx": &"sniper"},
	&"mag7": {"damage": 18.0, "cooldown": 0.5, "windup": 0.35, "engage": 11.0, "p_near": 0.63, "p_far": 0.08, "sfx": &"rifle"},
	&"sniper": {"damage": 70.0, "cooldown": 1.70, "windup": 0.90, "engage": 32.0, "p_near": 0.40, "p_far": 0.55, "sfx": &"sniper"},
}

@export var walk_speed := 2.6
@export var run_speed := 4.8
@export var strafe_speed := 2.6
@export var turn_speed := 9.0
@export var sight_range := 45.0
@export var sight_fov_deg := 120.0
@export var reaction_time := 0.45       ## pause between noticing an enemy and reacting

var bot_name := "Bot"
var slot := 0
var weapon_id: StringName = &"rifle"
var state := State.PATROL
var initial_state := State.SEARCH
var initial_goal := Vector3.ZERO
var target: Combatant                   ## current best enemy (may be out of sight: last known)
var awareness := 0.0
var can_see := false

var _prof: Dictionary
var _weapon: WeaponData
var _rounds: int
var _reserve: int
var _reload_left := 0.0
var _engage := 18.0
var _disengage := 25.0
var _active := false
var _next_state := -1
var _state_time := 0.0
var _sense_timer := 0.0
var _rescue_goal: Combatant
var _dist := 999.0
var _since_seen := 999.0
var _lost_los := 0.0
var _last_seen_pos := Vector3.ZERO
var _face_goal := Vector3.ZERO
var _repath_timer := 0.0
var _last_goal := Vector3(INF, INF, INF)
var _idle_left := 0.0
var _has_waypoint := false
var _waypoint := Vector3.ZERO
var _alert_left := 0.0
var _alert_time := 0.45
var _alert_goal := Vector3.ZERO
var _search_pos := Vector3.ZERO
var _scanning := false
var _scan_left := 0.0
var _scan_angle := 0.0
var _strafe_dir := 1.0
var _strafe_timer := 0.0
var _step_distance := 0.0
var _atk_cooldown := 1.0
var _winding := false
var _windup_left := 0.0
var _operator: Operator
var _tag: Label3D

@onready var model: Node3D = $Model
@onready var eyes: Marker3D = $Model/Eyes
@onready var muzzle: Marker3D = $Model/Gun/Muzzle
@onready var agent: NavigationAgent3D = $NavigationAgent3D
@onready var hit_body: HitBox = $HitBody
@onready var hit_head: HitBox = $HitHead

func _init() -> void:
	frozen = true

func is_alive() -> bool:
	return state != State.DEAD

func _ready() -> void:
	add_to_group("combatants")
	add_to_group("bots")
	health = max_health
	reaction_time *= [1.45, 1.0, 0.7][rules.bot_difficulty]
	# Player rays skip the friendly layer unless the round allows friendly fire.
	var hit_layer := 8 if team != TEAM_BLUE or rules.friendly_fire else 32
	hit_body.collision_layer = hit_layer
	hit_head.collision_layer = hit_layer
	hit_body.actor = self
	hit_head.actor = self
	_weapon = Catalog.weapon(weapon_id)
	_rounds = _weapon.mag_size
	_reserve = _weapon.reserve_start
	_prof = PROFILES.get(weapon_id, PROFILES[&"rifle"])
	_engage = _prof.engage
	_disengage = _engage + 7.0
	_operator = Operator.new(team, weapon_id, slot)
	model.add_child(_operator)
	if team == TEAM_BLUE:
		_add_name_tag()
	_sense_timer = randf() * SENSE_INTERVAL
	state = initial_state
	_search_pos = initial_goal
	_enter_state(state)
	# The navigation map only syncs on the physics tick after the first region/agent appears,
	# so wait before asking for paths.
	await get_tree().physics_frame
	await get_tree().physics_frame
	_active = true

func _add_name_tag() -> void:
	_tag = Label3D.new()
	_tag.text = bot_name.to_upper()
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.no_depth_test = true
	_tag.fixed_size = true
	_tag.pixel_size = 0.00092
	_tag.font_size = 38
	_tag.outline_size = 9
	_tag.modulate = Color("92edff")
	_tag.outline_modulate = Color("091c33")
	_tag.position = Vector3(0, 2.13, 0)
	model.add_child(_tag)

func _process(delta: float) -> void:
	if state == State.DEAD:
		return
	var motion := Vector3.ZERO if frozen else velocity * global_basis
	var windup := 1.0 - _windup_left / float(_prof.windup) if _winding else 0.0
	_operator.crawling = knocked
	_operator.reviving = is_instance_valid(revive_target)
	_operator.reload_progress = 1.0 - _reload_left / _weapon.reload_time if _reload_left > 0.0 else 0.0
	_operator.animate(delta, motion, state == State.ATTACK and _reload_left <= 0.0, windup)

# ------------------------------------------------------------------ main tick

func _physics_process(delta: float) -> void:
	if state == State.DEAD or frozen:
		_cancel_revive()
		return
	if knocked:
		_tick_bleed(delta)
		if knocked and _active:
			_crawl(delta)
		return
	if not _active:
		return
	if target != null and (not is_instance_valid(target) or not target.is_alive() or target.get_world_3d() != get_world_3d()):
		target = null
		can_see = false
		if state == State.CHASE or state == State.ATTACK:
			_search_pos = _last_seen_pos
			_request(State.SEARCH)
	if _reload_left > 0.0:
		_reload_left -= delta
		if _reload_left <= 0.0:
			_rounds = _weapon.mag_size if rules.unlimited_ammo else mini(_weapon.mag_size, _reserve)
			if not rules.unlimited_ammo:
				_reserve -= _rounds
	_state_time += delta
	_since_seen += delta
	_dist = 999.0
	if target != null:
		var flat := target.global_position - global_position
		flat.y = 0.0
		_dist = flat.length()

	_sense_timer -= delta
	if _sense_timer <= 0.0:
		_sense_timer = SENSE_INTERVAL
		_sense()
		_rescue_goal = _nearest_ally(true, 14.0) if rules.knock_revive else null
	_update_awareness(delta)

	_face_goal = Vector3.ZERO
	if _try_rescue(delta):
		return
	var desired := Vector3.ZERO
	match state:
		State.PATROL: desired = _tick_patrol(delta)
		State.ALERT: desired = _tick_alert(delta)
		State.CHASE: desired = _tick_chase(delta)
		State.ATTACK: desired = _tick_attack(delta)
		State.SEARCH: desired = _tick_search(delta)
	_move(desired, delta)
	_apply_pending_state()

func _crawl(delta: float) -> void:
	_face_goal = Vector3.ZERO
	var ally := _nearest_ally(false)
	var desired := Vector3.ZERO
	if ally and global_position.distance_to(ally.global_position) > 1.6:
		desired = _approach(ally, CRAWL_SPEED, delta)
	_move(desired, delta)

func _approach(ally: Combatant, speed: float, delta: float) -> Vector3:
	if not _los(aim_point(false), ally.aim_point(false)):
		return _path_velocity(ally.global_position, speed, delta)
	var dir := ally.global_position - global_position
	dir.y = 0.0
	return dir.normalized() * speed

func _try_rescue(delta: float) -> bool:
	if not rules.knock_revive or (can_see and target.is_standing() and _dist < 10.0):
		_cancel_revive()
		return false
	var ally := revive_target if is_instance_valid(revive_target) else _rescue_goal
	if not is_instance_valid(ally) or not ally.knocked or ally.is_queued_for_deletion():
		_cancel_revive()
		return false
	_winding = false
	if _tick_revive(ally, delta):
		_face_goal = (ally.global_position - global_position).normalized()
		_move(Vector3.ZERO, delta)
	else:
		_move(_approach(ally, run_speed, delta), delta)
	return true

# ------------------------------------------------------------------ perception

## Looks for the nearest visible enemy. Cheap to expensive: range, cone, then at most two rays.
func _sense() -> void:
	can_see = false
	var eye := eyes.global_position
	var forward := -global_basis.z
	var cos_half := cos(deg_to_rad(sight_fov_deg * 0.5))
	var best: Combatant = null
	var best_d2 := INF
	for node in world_nodes("combatants"):
		var c := node as Combatant
		if c == null or c.team == team or not c.is_alive():
			continue
		var chest := c.aim_point(false)
		var to := chest - eye
		var d2 := to.length_squared()
		if d2 > sight_range * sight_range or d2 >= best_d2:
			continue
		var flat := Vector3(to.x, 0, to.z)
		if flat.length_squared() > 4.0 and forward.dot(flat.normalized()) < cos_half:   # inside 2 m: always noticed
			continue
		if _los(eye, chest) or _los(eye, c.aim_point(true)):
			best = c
			best_d2 = d2
	if best != null:
		can_see = true
		target = best
		_since_seen = 0.0
		_last_seen_pos = best.global_position

func _los(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)     # world layer only
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _ray_end(a: Vector3, b: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r.position if not r.is_empty() else b

func _update_awareness(delta: float) -> void:
	if can_see:
		# Closer targets are noticed faster, so a player at the far end has time to react.
		var rate := remap(clampf(_dist, 4.0, 30.0), 4.0, 30.0, 7.0, 1.8)
		awareness = minf(awareness + rate * delta, 1.0)
		if awareness >= 1.0 and (state == State.PATROL or state == State.SEARCH):
			_request_alert(reaction_time, target.global_position)
	elif state == State.CHASE or state == State.ATTACK:
		awareness = 1.0
	else:
		awareness = maxf(awareness - 0.2 * delta, 0.0)

static func alert_bots(shooter: Combatant, origin: Vector3, loudness: float) -> void:
	for bot in shooter.world_nodes(&"bots"):
		(bot as Bot).hear(origin, loudness, shooter.team)

## Called when anyone fires: sound travels, walls don't matter. Only the other team reacts.
func hear(pos: Vector3, loudness: float, from_team: int) -> void:
	if from_team == team or not is_standing() or state == State.CHASE or state == State.ATTACK or not _active:
		return
	if global_position.distance_to(pos) > loudness:
		return
	_request_alert(0.3, pos)

# ------------------------------------------------------------------ state logic

func _tick_patrol(delta: float) -> Vector3:
	if _idle_left > 0.0:
		_idle_left -= delta
		return Vector3.ZERO
	if not _has_waypoint:
		_pick_waypoint()
		if not _has_waypoint:
			_idle_left = 1.0
			return Vector3.ZERO
	var flat := _waypoint - global_position
	flat.y = 0.0
	if flat.length() < 1.6:
		_has_waypoint = false
		_idle_left = randf_range(0.5, 1.4)
		return Vector3.ZERO
	return _path_velocity(_waypoint, walk_speed * 1.3, delta)

## Squads hunt: pick among the waypoints nearest to where a random living enemy was last
## known to be (rough intel, not exact positions), so rounds actually produce fights.
func _pick_waypoint() -> void:
	var points := world_nodes("waypoints")
	var focus := global_position
	var foes: Array[Combatant] = []
	for node in world_nodes("combatants"):
		var c := node as Combatant
		if c != null and c.team != team and c.is_alive():
			foes.append(c)
	if not foes.is_empty():
		focus = foes.pick_random().global_position
	points.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(focus) < b.global_position.distance_squared_to(focus))
	points = points.slice(0, 3)
	points.shuffle()
	for point in points:
		if point.global_position.distance_to(global_position) > 4.0:
			_waypoint = point.global_position
			_has_waypoint = true
			return

func _tick_alert(delta: float) -> Vector3:
	var to := _alert_goal - global_position
	to.y = 0.0
	if to.length_squared() > 0.01:
		_face_goal = to.normalized()
	_alert_left -= delta
	if _alert_left <= 0.0:
		_search_pos = _alert_goal
		_request(State.CHASE if can_see else State.SEARCH)
	return Vector3.ZERO

func _tick_chase(delta: float) -> Vector3:
	if target == null:
		_request(State.SEARCH)
		return Vector3.ZERO
	if can_see and _dist <= _engage and _state_time > 0.35:
		_request(State.ATTACK)
		return Vector3.ZERO
	var goal := target.global_position if can_see else _last_seen_pos
	if not can_see and _state_time > 0.5 and (agent.is_navigation_finished() or _since_seen > 6.0):
		_search_pos = _last_seen_pos
		_request(State.SEARCH)
		return Vector3.ZERO
	return _path_velocity(goal, run_speed, delta)

func _tick_attack(delta: float) -> Vector3:
	if target == null:
		_request(State.SEARCH)
		return Vector3.ZERO
	_lost_los = 0.0 if can_see else _lost_los + delta
	if _state_time > 0.4 and (_lost_los > 0.8 or _dist > _disengage):
		_request(State.CHASE)
		return Vector3.ZERO

	var to_t := target.global_position - global_position
	to_t.y = 0.0
	var fwd := to_t.normalized() if to_t.length_squared() > 0.01 else -global_basis.z
	_face_goal = fwd

	_strafe_timer -= delta
	if _strafe_timer <= 0.0 or is_on_wall():
		_strafe_dir = -_strafe_dir
		_strafe_timer = randf_range(1.2, 2.4)
	var move := fwd.cross(Vector3.UP) * _strafe_dir * strafe_speed
	if _dist > _engage * 0.75:
		move += fwd * 1.8
	elif _dist < minf(6.0, _engage * 0.5):
		move -= fwd * 2.0

	if _winding:
		_windup_left -= delta
		move *= 0.35
		if _windup_left <= 0.0:
			_winding = false
			_fire()
			_atk_cooldown = _prof.cooldown * randf_range(0.8, 1.3)
	else:
		_atk_cooldown -= delta
		if _atk_cooldown <= 0.0 and can_see and _rounds > 0:
			_winding = true
			_windup_left = _prof.windup
			SFX.play_3d(&"enemy_charge", muzzle.global_position, -8.0)
	return move

func _tick_search(delta: float) -> Vector3:
	if not _scanning:
		var flat := _search_pos - global_position
		flat.y = 0.0
		if flat.length() < 1.8 or (_state_time > 0.8 and agent.is_navigation_finished()):
			_scanning = true
			_scan_left = 2.4
			_scan_angle = rotation.y
		else:
			return _path_velocity(_search_pos, run_speed * 0.8, delta)
	_scan_left -= delta
	_scan_angle += delta * 1.7
	_face_goal = Vector3(-sin(_scan_angle), 0.0, -cos(_scan_angle))
	if _scan_left <= 0.0:
		_request(State.PATROL)
	return Vector3.ZERO

# ------------------------------------------------------------------ queued transitions

func _request(s: State) -> void:
	if s != state and s != _next_state:
		_next_state = s

func _request_alert(time: float, goal: Vector3) -> void:
	if state == State.DEAD or state == State.CHASE or state == State.ATTACK:
		return
	_alert_time = time
	_alert_goal = goal
	_request(State.ALERT)

func _apply_pending_state() -> void:
	if _next_state < 0:
		return
	var s := _next_state as State
	_next_state = -1
	_exit_state(state)
	state = s
	_state_time = 0.0
	_enter_state(s)

func _enter_state(s: State) -> void:
	_repath_timer = 0.0
	match s:
		State.PATROL:
			_has_waypoint = false
			_idle_left = 0.3
		State.ALERT:
			_alert_left = _alert_time
		State.ATTACK:
			_atk_cooldown = randf_range(0.3, 0.7)
			_winding = false
			_strafe_dir = 1.0 if randf() < 0.5 else -1.0
			_strafe_timer = randf_range(0.8, 1.6)
			_lost_los = 0.0
		State.SEARCH:
			_scanning = false

func _exit_state(s: State) -> void:
	if s == State.ATTACK:
		_winding = false

# ------------------------------------------------------------------ movement

## Desired horizontal velocity along the navmesh path. Repaths only when the goal has moved
## more than a metre, or about once a second, never every frame.
func _path_velocity(goal: Vector3, speed: float, delta: float) -> Vector3:
	_repath_timer -= delta
	if _repath_timer <= 0.0 or goal.distance_squared_to(_last_goal) > 1.0:
		_repath_timer = 1.0
		_last_goal = goal
		agent.target_position = goal
	if agent.is_navigation_finished():
		return Vector3.ZERO
	var d := agent.get_next_path_position() - global_position
	d.y = 0.0
	if d.length_squared() < 0.0001:
		return Vector3.ZERO
	return d.normalized() * speed

func _separation() -> Vector3:
	var push := Vector3.ZERO
	for other in world_nodes("bots"):
		if other == self:
			continue
		var d: Vector3 = global_position - other.global_position
		d.y = 0.0
		var l := d.length()
		if l < 1.4 and l > 0.001:
			push += d / l * (1.4 - l)
	return push

func _move(desired: Vector3, delta: float) -> void:
	var v := (desired + _separation() * 2.0).limit_length(CRAWL_SPEED if knocked else run_speed)
	var h := Vector2(velocity.x, velocity.z).move_toward(Vector2(v.x, v.z), 30.0 * delta)
	velocity.x = h.x
	velocity.z = h.y
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()
	if is_on_floor() and is_standing():
		_step_distance += h.length() * delta
		if _step_distance >= 2.5:
			play_step(-15.0)
			_step_distance = 0.0

	var face := _face_goal
	if face == Vector3.ZERO and v.length() > 0.3:
		face = v.normalized()
	if face != Vector3.ZERO:
		rotation.y = lerp_angle(rotation.y, atan2(-face.x, -face.z), 1.0 - exp(-turn_speed * delta))

# ------------------------------------------------------------------ combat

func _fire() -> void:
	if not is_standing() or revive_target or not is_instance_valid(target) or not target.is_alive() or _rounds <= 0:
		return
	_rounds -= 1
	if _rounds == 0 and (rules.unlimited_ammo or _reserve > 0):
		_reload_left = _weapon.reload_time
		SFX.play_3d(&"reload", global_position, -6.0)
	var from := muzzle.global_position
	var head: bool = randf() < [0.06, 0.14, 0.23][rules.bot_difficulty]
	var aim := target.aim_point(head)
	var d := from.distance_to(aim)
	var p_hit := clampf(remap(d, 4.0, 26.0, _prof.p_near, _prof.p_far), 0.0, 0.9)
	p_hit *= lerpf(1.0, 0.65, clampf(Vector2(target.velocity.x, target.velocity.z).length() / 6.0, 0.0, 1.0))
	p_hit *= [0.72, 1.0, 1.15][rules.bot_difficulty]
	var hit := _los(from, aim) and randf() < minf(p_hit, 0.95)
	var end := aim
	if not hit:
		var miss := Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1)).normalized()
		end = _ray_end(from, aim + miss * randf_range(0.8, 1.6))
	SFX.play_3d(_prof.sfx, from, -2.0)
	var tip := _operator.fire()
	Fx.flash(tip, Color("ffcd82"))
	Fx.tracer(tip, end, Color("dbb784"))
	alert_bots(self, from, 28.0)
	if hit:
		var multiplier := _weapon.headshot_multiplier if head else 1.0
		target.take_damage(_prof.damage * multiplier, global_position, head, self)

func aim_point(head: bool) -> Vector3:
	if knocked:
		return global_position + global_basis * (Vector3(0, 0.58, -0.83) if head else Vector3(0, 0.46, 0))
	return super.aim_point(head)

func _on_damage_received(_amount: float, _point: Vector3, attacker: Combatant, down: bool) -> void:
	_operator.flinch()
	SFX.play_3d(&"enemy_hurt", global_position + Vector3(0, 1.2, 0), -6.0)
	if down:
		_winding = false
		_next_state = -1
		can_see = false
		target = null
		# Tilt the rig and both damage zones together; keep the navigation root upright.
		model.transform = Transform3D(Basis(Vector3.RIGHT, -1.43), Vector3(0, 0.35, 0.77))
		hit_body.transform = model.transform
		hit_head.transform = model.transform
		if _tag:
			_tag.position = model.to_local(global_position + Vector3.UP * 1.1)
			_tag.text = bot_name.to_upper() + "  +"
	if not knocked and attacker != null and attacker.team != team and attacker.is_alive():
		target = attacker
		_last_seen_pos = attacker.global_position
		awareness = 1.0
		_request_alert(0.15, attacker.global_position)

func _on_revived() -> void:
	model.transform = Transform3D.IDENTITY
	hit_body.transform = Transform3D.IDENTITY
	hit_head.transform = Transform3D.IDENTITY
	if _tag:
		_tag.position = Vector3.UP * 2.13
		_tag.text = bot_name.to_upper()
	state = State.PATROL
	_enter_state(state)
	_sense_timer = 0.0

func _die(headshot: bool, killer: Combatant) -> void:
	state = State.DEAD
	remove_from_group("combatants")
	remove_from_group("bots")
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	hit_body.set_deferred("collision_layer", 0)
	hit_head.set_deferred("collision_layer", 0)
	if _tag:
		_tag.hide()
	SFX.play_3d(&"enemy_die", global_position + Vector3(0, 1.0, 0), -2.0)
	died.emit(self, headshot, killer)
	var tw := create_tween()
	var fall := -PI * 0.5 if model.rotation.x < 0.0 else PI * 0.5
	tw.tween_property(model, "rotation:x", fall, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(model, "position:y", 0.23, 0.4)
	tw.tween_interval(6.0)
	tw.tween_callback(hide)
	# Preserve this actor's identity for any outstanding bleed-out credit.
	tw.tween_interval(BLEED_SECONDS)
	tw.tween_callback(queue_free)

func debug_text() -> String:
	return "%s %s %s aw=%.2f %s" % [bot_name, weapon_id, State.keys()[state], awareness, "SEES" if can_see else ""]
