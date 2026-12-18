class_name FieldGear
extends Node3D
## One per actor. Servers supply only button edges and aim. Clients can share one
## replica for all launch / blast events; projectile IDs are unique across actors.

signal changed(grenades: int)
signal thrown
signal launched(id: int, origin: Vector3, velocity: Vector3, remaining: float)
signal blasted(id: int, center: Vector3)

const FUSE := 3.5
const RADIUS := 6.0
const DAMAGE := 300.0
const WORLD := 1
const GRAVITY := Vector3.DOWN * 20.0
const CLEARANCE := 0.085
const View := preload("res://scripts/grenade_view.gd")

class Flight:
	var id: int
	var point: Vector3
	var travel: Vector3
	var remaining: float
	var resting := false
	var model: MeshInstance3D

	func _init(key: int, origin: Vector3, velocity: Vector3, time: float) -> void:
		id = key
		point = origin
		travel = velocity
		remaining = time
		resting = velocity.is_zero_approx()

static var _next_id := 0
var grenades := 0
var replica := false
var active := false:
	set(value):
		active = value
		if not active:
			_cancel_cook()
			if _view:
				_view.clear_warning()

var cooking := false
var cook_left := 0.0
var _actor: Combatant
var _player: Player
var _view: View
var _orbs: Array[Flight] = []
var _cooldown := 0.0
var _preview_wait := 0.0
var _query := PhysicsRayQueryParameters3D.new()

func setup(actor: Combatant, server_only := false) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_actor = actor
	_query.collision_mask = WORLD
	if actor is Player:
		actor.field_gear = self
	if not server_only and actor is Player:
		_player = actor
		_view = View.new()
		add_child(_view)
		_view.setup(_player)

func reset(count: int) -> void:
	_cancel_cook()
	grenades = count
	_cooldown = 0.0
	_orbs.clear()
	if _view:
		_view.reset()
	changed.emit(grenades)

func add_charge(item: StringName) -> void:
	if item == &"grenade" and grenades >= 0:
		grenades += 1
		changed.emit(grenades)

func _can_throw() -> bool:
	return (active and is_instance_valid(_actor) and _actor.is_standing()
		and not (_actor is Player and _actor.healing)
		and not _actor.frozen and not is_instance_valid(_actor.revive_target))

func begin_cook() -> bool:
	if cooking or grenades == 0 or _cooldown > 0.0 or not _can_throw():
		return false
	cooking = true
	cook_left = FUSE
	_preview_wait = 0.0
	if _actor is Player:
		_actor.weapons.interrupt()
	if _view:
		_view.begin()
	return true

func _cancel_cook() -> void:
	if cooking and _view:
		_view.finish(false)
	cooking = false
	cook_left = 0.0

func _spend() -> void:
	cooking = false
	cook_left = 0.0
	if grenades < 0:
		_cooldown = 1.0
	elif not replica:
		grenades -= 1
	changed.emit(grenades)

func release_throw(direction: Vector3) -> bool:
	if not cooking or not _can_throw() or not direction.is_finite() or direction.is_zero_approx():
		return false
	var origin := _origin(direction)
	var velocity := _velocity(direction)
	var remaining := cook_left
	_spend()
	if _view:
		_view.finish(true)
	thrown.emit()
	if not replica:
		_next_id += 1
		_spawn(_next_id, origin, velocity, remaining)
		launched.emit(_next_id, origin, velocity, remaining)
	return true

## Replay the server's initial conditions. No client impact can trigger damage.
func play_launch(id: int, origin: Vector3, velocity: Vector3, remaining: float) -> void:
	if not replica or not active:
		return
	for flight in _orbs:
		if flight.id == id:
			# A later snapshot corrects a predicted bounce without spawning a second model.
			flight.point = origin
			flight.travel = velocity
			flight.resting = velocity.is_zero_approx()
			flight.remaining = remaining
			if flight.model:
				flight.model.global_position = origin
			return
	_spawn(id, origin, velocity, remaining)

func play_blast(id: int, center: Vector3) -> void:
	if not replica or not active:
		return
	for flight in _orbs:
		if flight.id == id:
			_remove(flight)
			break
	if _view:
		_view.explode(center)

func _spawn(id: int, origin: Vector3, velocity: Vector3, remaining: float) -> void:
	var flight := Flight.new(id, origin, velocity, remaining)
	if _view:
		flight.model = _view.projectile(origin)
	_orbs.append(flight)

func _remove(flight: Flight) -> void:
	_orbs.erase(flight)
	if flight.model:
		flight.model.queue_free()
	if _view:
		_view.clear_warning()

func _physics_process(delta: float) -> void:
	if not active:
		return
	_cooldown = move_toward(_cooldown, 0.0, delta)
	for i in range(_orbs.size() - 1, -1, -1):
		_advance(_orbs[i], delta)
	if _view and not _orbs.is_empty():
		_warn()
	if not _can_throw():
		_cancel_cook()
		return
	if _player and Input.is_action_just_pressed(&"grenade"):
		if not begin_cook():
			SFX.play(&"denied")
	if not cooking:
		return
	if _player and not Input.is_action_pressed(&"grenade"):
		release_throw(-_player.camera_rig.global_basis.z)
		return
	cook_left = maxf(0.0, cook_left - delta)
	if cook_left <= 0.00001:
		_spend()
		if _view:
			_view.finish(false)
		if not replica:
			_next_id += 1
			_burst(_actor.aim_point(false), _next_id)
	elif _view:
		_view.hold(cook_left, FUSE)
		_preview_wait -= delta
		if _preview_wait <= 0.0:
			_preview_wait = 1.0 / 15.0
			_draw_arc()

func _warn() -> void:
	var closest: Flight
	var distance := RADIUS + 4.0
	for flight in _orbs:
		var d := _actor.aim_point(false).distance_to(flight.point)
		if d < distance:
			closest = flight
			distance = d
	if closest and _player.is_alive():
		_view.warn(closest.point, closest.remaining)
	else:
		_view.clear_warning()

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	_query.from = a
	_query.to = b
	return get_world_3d().direct_space_state.intersect_ray(_query)

func _origin(direction: Vector3) -> Vector3:
	var eye := _actor.aim_point(true)
	var side := direction.cross(Vector3.UP).normalized()
	var hand := eye + side * 0.24 - Vector3.UP * 0.17 + direction.normalized() * 0.11
	return hand if _ray(eye, hand).is_empty() else eye

static func _velocity(direction: Vector3) -> Vector3:
	return direction.normalized() * 13.0 + Vector3.UP * 6.5

## The preview and the live projectile use the same cover queries and response.
func _step(flight: Flight, dt: float) -> bool:
	var end := flight.point + (flight.travel + GRAVITY * dt * 0.5) * dt
	flight.travel += GRAVITY * dt
	var hit := _ray(flight.point, end)
	if hit.is_empty():
		flight.point = end
		return false
	var normal: Vector3 = hit.normal
	flight.point = hit.position + normal * CLEARANCE
	flight.travel = flight.travel.slide(normal) * 0.68 - normal * flight.travel.dot(normal) * 0.43
	if normal.y > 0.7 and flight.travel.length_squared() < 2.25:
		flight.resting = true
		flight.travel = Vector3.ZERO
	return true

func _draw_arc() -> Vector3:
	var direction := -_player.camera_rig.global_basis.z
	var start := _origin(direction)
	var flight := Flight.new(0, start, _velocity(direction), cook_left)
	var step := 1.0 / Engine.physics_ticks_per_second
	var spacing := maxi(1, roundi(Engine.physics_ticks_per_second / 20.0))
	var i := 0
	var count := 0
	while flight.remaining > 0.00001 and count < View.DOTS:
		var delta := minf(step, flight.remaining)
		var bounce := _step(flight, delta)
		flight.remaining -= delta
		i += 1
		var last := flight.resting or flight.remaining <= 0.00001
		if bounce or last or i % spacing == 0:
			_view.dot(count, flight.point, start.distance_to(flight.point), bounce, last)
			count += 1
		if last:
			break
	_view.show_arc(count)
	return flight.point

func _advance(flight: Flight, delta: float) -> void:
	var dt := minf(delta, flight.remaining)
	flight.remaining = maxf(0.0, flight.remaining - delta)
	if not flight.resting and dt > 0.0:
		var bounce := _step(flight, dt)
		if _view:
			flight.model.global_position = flight.point
			flight.model.rotate_x(dt * 12.0)
			if bounce:
				_view.bounce(flight.point)
	if flight.remaining <= 0.00001 and not replica:
		_remove(flight)
		_burst(flight.point, flight.id)

static func blast_damage(distance: float) -> float:
	return DAMAGE * (1.0 - smoothstep(0.0, RADIUS, distance))

func _burst(center: Vector3, id := 0) -> void:
	if replica:
		return
	blasted.emit(id, center)
	if _view:
		_view.explode(center)
	var confirmed := false
	var killed := false
	for member in _actor.world_nodes(&"combatants"):
		var actor := member as Combatant
		if not actor or not actor.is_alive():
			continue
		# Distance to the body axis makes a direct hit at the feet full damage.
		var body := actor.global_position
		body.y = clampf(center.y, body.y, actor.aim_point(true).y)
		var damage := blast_damage(center.distance_to(body))
		if damage <= 0.0 or not _ray(center, actor.aim_point(false)).is_empty():
			continue
		var attacker := _actor if actor != _actor else null
		var result := actor.take_damage(damage, center, false, attacker, &"grenade")
		if attacker and not result.is_empty():
			confirmed = true
			killed = killed or result.get("killed", false)
	if confirmed and _player:
		_player.weapons.hit_confirmed.emit(killed, false)
