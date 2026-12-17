extends Camera3D

const Catalog := preload("res://scripts/weapons/catalog.gd")
const Controls := preload("res://scripts/player/client_controls.gd")

var controls: Controls
var prefs: Dictionary
var yaw := 0.0
var pitch := 0.0
var _wanted := Vector2.ZERO
var _recoil := 0.0
var _step := 0.0
var _height := 1.58
var _zoom := 0.0
var _distance := 1.0
var _over_shoulder := false
var _model: Node3D
var _weapon_id := ""
var _probe := PhysicsShapeQueryParameters3D.new()

func _ready() -> void:
	current = true
	near = 0.012
	far = 250
	var sphere := SphereShape3D.new()
	sphere.radius = 0.17
	_probe.shape = sphere
	_probe.collision_mask = 1

func reset(player: Dictionary) -> void:
	yaw = player.yaw
	pitch = player.pitch
	_wanted = Vector2(yaw,pitch)
	_height = _eye_height(player)
	_recoil = 0
	_zoom = 0
	_distance = 1

func look(motion: Vector2) -> void:
	var sensitivity: float = prefs.scope if controls.held("scope") else (prefs.ads if controls.aiming() else prefs.camera)
	_wanted -= motion * (sensitivity * 0.0031)
	_wanted.x = wrapf(_wanted.x,-PI,PI)
	_wanted.y = clampf(_wanted.y,-1.46,1.46)

func effect(event: Dictionary) -> void:
	if event.type == "shot":
		var spec := Catalog.get_weapon(event.weapon)
		_recoil = minf(_recoil + spec.recoil * (0.5 if controls.aiming() else 1.0), 0.09)
		if _model:
			_model.fire()
	elif event.type == "reload" and _model:
		_model.reload_weapon()

func _eye_height(player: Dictionary) -> float:
	return 0.48 if player.status == "down" else (1.04 if player.crouch else 1.58)

func _assist(delta: float, player: Dictionary, players: Dictionary, head_only: bool) -> void:
	var strength := clampf(prefs.assist,0,1)
	if strength <= 0 or not (controls.aiming() or controls.held("fire")):
		return
	var origin: Vector3 = player.pos + Vector3.UP * _eye_height(player)
	var heading := -basis.z
	var limit := 0.996 if not controls.held("scope") else 0.9993
	var best := limit
	var target := Vector3.ZERO
	for enemy in players.values():
		if enemy.team == player.team or enemy.status == "out":
			continue
		var mark: Vector3 = enemy.pos + Vector3.UP * _eye_height(enemy)
		var head := mark + Vector3.UP * 0.055
		if enemy.status == "down":
			head += Vector3(0,0,-0.5).rotated(Vector3.UP,enemy.yaw)
		# A player's own high aim should not be pulled down to center mass.
		var body := mark - Vector3.UP * (0.2 if enemy.status=="down" else 0.45)
		for point in ([head] if head_only else [body,head]):
			var direction := position.direction_to(point)
			var alignment := heading.dot(direction)
			if alignment <= best or origin.distance_squared_to(point) > 4900.0:
				continue
			var ray := PhysicsRayQueryParameters3D.create(origin,point,1)
			if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				target = direction
				best = alignment
	if best > limit:
		var blend := 1.0-exp(-delta*10.0*strength*smoothstep(limit,1.0,best))
		_wanted.x += angle_difference(atan2(-heading.x,-heading.z),atan2(-target.x,-target.z)) * blend
		_wanted.y = clampf(_wanted.y + (asin(target.y)-asin(heading.y)) * blend,-1.46,1.46)

func aim_angles(player: Dictionary, players: Dictionary) -> Vector2:
	if not _over_shoulder:
		return Vector2(yaw,pitch)
	# Converge the offset camera on the reticle. Only angles leave the client.
	var forward := -basis.z
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(position,position+forward*160.0,1)
	var surface: Vector3 = space.intersect_ray(ray).get("position",ray.to)
	var depth := position.distance_to(surface)
	for other in players.values():
		if other == player or other.status == "out":
			continue
		var height := _eye_height(other)+0.27
		var center: Vector3 = other.pos + Vector3.UP*height*0.5
		var projected := forward.dot(center-position)
		if projected <= 0 or projected > depth:
			continue
		var gap := position+forward*projected-center
		if absf(gap.y)<=height*0.5 and Vector2(gap.x,gap.z).length_squared() < 0.14:
			depth = projected
	var eye: Vector3 = player.pos + Vector3.UP*_eye_height(player)
	var aim := eye.direction_to(position+forward*depth)
	if aim.dot(forward) < 0.5:
		return Vector2(yaw,pitch)
	return Vector2(atan2(-aim.x,-aim.z),asin(aim.y))

func track(delta: float, avatar: Node3D, player: Dictionary, state: Dictionary, head_only: bool, spectating: bool, speed: float) -> void:
	var live: bool = state.phase=="live" and not spectating and player.status=="up"
	if spectating:
		_wanted = Vector2(player.yaw,player.pitch)
	elif live:
		_assist(delta,player,state.players,head_only)
	var smooth := 1.0-exp(-delta*36)
	_recoil *= exp(-delta*10.0)
	yaw = lerp_angle(yaw,_wanted.x,smooth)
	pitch = clampf(lerpf(pitch,_wanted.y+_recoil,smooth),-1.5,1.5)
	_height = lerpf(_height,_eye_height(player),1.0-exp(-delta*23))
	var aim := controls.aiming() and live
	var scope := controls.held("scope") and live
	_zoom = lerpf(_zoom,float(aim),1.0-exp(-delta*19))
	fov = lerpf(fov, (23.0 if scope else 47.0) if aim else 71.0,1.0-exp(-delta*19))
	var first_person: bool = (prefs.fpp or scope) and player.status=="up" and not spectating
	var origin := avatar.position + Vector3.UP * _height
	var view := Basis.from_euler(Vector3(pitch,yaw,0))
	if not first_person:
		var offset := view * Vector3(0.66,0.22,1.84).lerp(Vector3(0.47,0.09,1.19),_zoom)
		_probe.transform = Transform3D(Basis.IDENTITY,origin)
		_probe.motion = offset
		var fraction := get_world_3d().direct_space_state.cast_motion(_probe)[0]
		_distance = minf(fraction, _distance + delta*4.0)
		first_person = _distance < 0.32
		position = origin + offset * _distance
		look_at(origin-view.z*14.0)
	if first_person:
		position = origin
		basis = view
	_over_shoulder = not first_person
	avatar.visible = not first_person
	_viewmodel(delta,player,first_person and not scope and player.status=="up",speed)

func _viewmodel(delta: float, player: Dictionary, show_model: bool, speed: float) -> void:
	if not show_model:
		if _model:
			_model.hide()
		return
	if player.weapon != _weapon_id:
		_weapon_id = player.weapon
		if _model:
			_model.free()
		_model = Catalog.model(_weapon_id)
		_model.set_first_person(player.team)
		add_child(_model)
		# Keep the view model close to the near plane to avoid intersecting cover.
		_model.scale = Vector3.ONE * 0.22
	_model.show()
	_step += delta * speed * 2.3
	var bob := Vector3(sin(_step),absf(cos(_step)),0) * minf(speed * 0.002,0.012)
	var ads_drop := 0.315 if player.weapon=="awm" else 0.24
	_model.position = (Vector3(0.19,-0.265,-0.36).lerp(Vector3(0,-ads_drop,-0.51),_zoom)+bob) * 0.22
	_model.rotation.y = 0.11*(1.0-_zoom)
