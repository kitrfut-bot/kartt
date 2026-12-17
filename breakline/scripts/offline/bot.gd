extends RefCounted

const Fighter := preload("res://scripts/combat/fighter.gd")
const Routes := preload("res://scripts/offline/routes.gd")
const THINK_PERIOD := 0.1
const REACTION := [0.65, 0.38, 0.2]
const TURN_RATE := [2.6, 4.2, 6.2]
const AIM_ERROR := [0.047, 0.027, 0.012]

var actor: Fighter
var preferred: String
var _level: int
var _think_in := 0.0
var _turn_time := 0.0
var _focus := ""
var _reaction := 0.0
var _aim_error := Vector2.ZERO
var _next_burst := 0.0
var _strafe := 1.0
var _strafe_time := 0.0
var _goal := Vector3.ZERO
var _patrol_time := 0.0
var _repath := 0.0
var _path := PackedVector3Array()
var _next := 0
var _last_position := Vector3.ZERO
var _blocked_time := 0.0

func _init(fighter: Fighter, difficulty: int, pick: String) -> void:
	actor = fighter
	_level = clampi(difficulty, 0, 2)
	preferred = pick

func reset(destination: Vector3) -> void:
	_focus = ""
	_think_in = randf_range(0.0, THINK_PERIOD)
	_turn_time = 0.0
	_next_burst = 0.0
	_strafe_time = 0.0
	_last_position = actor.position
	_blocked_time = 0.0
	_repath = 0.0
	_path.clear()
	_set_goal(destination, 12.0)

func _set_goal(point: Vector3, duration: float) -> void:
	point.y = 0.0
	if point.distance_squared_to(_goal) > 2.0:
		_repath = 0.0
	_goal = point
	_patrol_time = duration

func hear(point: Vector3) -> void:
	if _focus.is_empty() and actor.position.distance_squared_to(point) < 625.0:
		_set_goal(point + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), 6.0)

func step(delta: float, game: Node, routes: Routes) -> void:
	if actor.status == "out":
		return
	_think_in -= delta
	_turn_time += delta
	if _think_in > 0:
		return
	_think_in += THINK_PERIOD
	var elapsed := _turn_time
	_turn_time = 0.0
	_repath -= elapsed
	_patrol_time -= elapsed
	_next_burst -= elapsed
	_strafe_time -= elapsed
	_reaction -= elapsed
	var request := {}
	var direction := Vector3.ZERO
	var enemy: Fighter
	var ally: Fighter
	var nearest := INF
	var rescue := INF
	var eye := actor.eye()
	var forward := Vector3.FORWARD.rotated(Vector3.UP, actor.yaw)
	for other: Fighter in game.fighters.values():
		if other == actor or other.status == "out":
			continue
		var gap := other.position - actor.position
		var distance := gap.length()
		if actor.team == other.team:
			var eligible := other.status == "down" and (other.reviver.is_empty() or other.reviver == actor.id)
			if actor.status == "down":
				eligible = other.status == "up"
			if eligible and distance < rescue:
				ally = other
				rescue = distance
			continue
		if actor.status != "up" or (distance > 5.0 and forward.dot(gap.normalized()) < 0.05):
			continue
		var weight := distance + (30.0 if other.status == "down" else 0.0)
		if weight < nearest and game.world.visible_between(eye, other.eye()):
			enemy = other
			nearest = weight

	if actor.status == "down":
		if ally and rescue > 1.5 and actor.reviver.is_empty():
			_set_goal(ally.position, 2.0)
			direction = _navigate(routes)
	elif ally and (not actor.revive_target.is_empty() or not enemy or nearest > 12.0) and rescue < 15.0:
		_focus = ""
		if rescue < 2.25 and game.world.visible_between(eye, ally.eye()):
			request.revive = true
		else:
			_set_goal(ally.position, 2.0)
			direction = _navigate(routes)
	elif enemy:
		_set_goal(enemy.position, 5.0)
		direction = _engage(enemy, game.settings.head_only, elapsed, request)
	else:
		_focus = ""
		if _patrol_time <= 0 or actor.position.distance_squared_to(_goal) < 2.0:
			var far_side: Vector3 = game.world.arena.spawn_point(1 - actor.team, randi_range(0, 3))
			var point := Vector3(randf_range(-13.0, 13.0), 0, randf_range(-14.0, 14.0))
			_set_goal(far_side if randf() < 0.25 else point, 8.0)
		direction = _navigate(routes)
		request.sprint = actor.position.distance_squared_to(_goal) > 64.0
		var clip: Dictionary = actor.stock[actor.weapon.id]
		request.reload = clip.ammo < actor.weapon.magazine * 0.5 and clip.reserve != 0

	var ammo: Dictionary = actor.stock[actor.weapon.id]
	if ammo.ammo == 0 and ammo.reserve == 0:
		for code in actor.stock:
			if actor.stock[code].ammo > 0:
				game.command(actor.id, "switch", {"id": code})
				break
	if not request.has("yaw") and not direction.is_zero_approx():
		request.yaw = rotate_toward(actor.yaw, atan2(-direction.x, -direction.z), elapsed * 5.0)
		request.pitch = move_toward(actor.pitch, 0.0, elapsed * 3.0)
	if direction.length_squared() > 0.2 and actor.position.distance_squared_to(_last_position) < 0.01:
		_blocked_time += elapsed
	else:
		_blocked_time = 0.0
	_last_position = actor.position
	if _blocked_time > 0.45:
		direction = direction.rotated(Vector3.UP, _strafe * 1.2)
		request.jump = actor.status == "up"
		_repath = 0.0
		if _blocked_time > 1.1:
			_patrol_time = 0.0
			_blocked_time = 0.0
	var local := direction.rotated(Vector3.UP, -float(request.get("yaw", actor.yaw)))
	request.move = Vector2(local.x, -local.z)
	game.frame(actor.id, request)

func _navigate(routes: Routes) -> Vector3:
	var pos := actor.position
	pos.y = 0.0
	if _repath <= 0:
		_path = routes.path(pos, _goal)
		_next = 1 if _path.size() > 1 else 0
		_repath = randf_range(0.45, 0.75)
	while _next < _path.size() and pos.distance_squared_to(_path[_next]) < 0.25:
		_next += 1
	if _next < _path.size():
		return pos.direction_to(_path[_next])
	return pos.direction_to(_goal)

func _engage(enemy: Fighter, heads_only: bool, elapsed: float, request: Dictionary) -> Vector3:
	if enemy.id != _focus:
		_focus = enemy.id
		_reaction = REACTION[_level]
		_next_burst = 0.0
	if _next_burst <= 0:
		_next_burst = randf_range(0.65, 1.2)
		_aim_error = Vector2.from_angle(randf() * TAU) * randf() * float(AIM_ERROR[_level])
	if _strafe_time <= 0:
		_strafe_time = randf_range(0.65, 1.6)
		_strafe = -_strafe
	var head := heads_only or (_level == 2 and _aim_error.length() < 0.005)
	var aim := enemy.head.global_position if head else enemy.torso.global_position
	var gap := aim - actor.eye()
	var distance := gap.length()
	var heading := gap.normalized()
	var yaw := atan2(-heading.x, -heading.z) + _aim_error.x
	var pitch := asin(clampf(heading.y, -1.0, 1.0)) + _aim_error.y
	var turn := elapsed * float(TURN_RATE[_level])
	request.yaw = rotate_toward(actor.yaw, yaw, turn)
	request.pitch = move_toward(actor.pitch, pitch, turn)
	var aligned := absf(angle_difference(request.yaw, yaw)) < 0.055 and absf(request.pitch - pitch) < 0.055
	var close := distance < actor.weapon.distance * 0.95
	request.fire = _reaction <= 0.0 and aligned and close and _next_burst > 0.17
	request.ads = close and (distance > 9.0 or heads_only)
	heading.y = 0.0
	heading = heading.normalized()
	var ideal := minf(actor.weapon.distance * 0.3, 13.0)
	if distance > ideal:
		return heading
	var retreat := -0.6 if distance < 3.0 else 0.0
	return heading * retreat + heading.cross(Vector3.UP) * _strafe * 0.65
