extends CharacterBody3D

const Catalog := preload("res://scripts/weapons/catalog.gd")
const Weapon := preload("res://scripts/weapons/weapon.gd")
const INPUT_TIMEOUT := 0.35

@onready var hits: Area3D = $Hits
@onready var head: CollisionShape3D = $Hits/Head
@onready var torso: CollisionShape3D = $Hits/Torso
@onready var hull: CollisionShape3D = $Hull

var id: String
var team: int
var online: bool
var hp := 100
var status := "up"
var kills := 0
var coins: int
var walls: int
var grenades: int
var weapon: Weapon
var stock := {}
var limited_ammo: bool
var reload_left := 0.0
var delay := 0.0
var bloom := 0.0
var bleed := 0.0
var knocked_by := ""
var revive_target := ""
var reviver := ""
var progress := 0.0
var hurt_delay := 0.0

var yaw := 0.0
var pitch := 0.0
var eye_height := 1.58
var crouched := false
var move := Vector2.ZERO
var firing: bool:
	get:
		return _trigger_held or _trigger_pressed
var ads := false
var sprint := false
var duck := false
var helping := false
var jump := false
var reload_pressed := false
var wall := false
var grenade := false
var input_age := 0.0
var _clearance := PhysicsShapeQueryParameters3D.new()
var _trigger_held := false
var _trigger_pressed := false

func setup(player: Dictionary, settings: Dictionary) -> void:
	var test := CapsuleShape3D.new()
	test.radius = 0.315
	test.height = 1.82
	_clearance.shape = test
	_clearance.collision_mask = 3
	_clearance.exclude = [get_rid()]
	id = player.id
	team = player.team
	online = player.online
	coins = settings.coins
	limited_ammo = settings.ammo
	acquire("ump")
	if player.equipped != "ump" and Catalog.get_weapon(player.equipped) != null:
		acquire(player.equipped)

func acquire(code: String) -> void:
	weapon = Catalog.get_weapon(code)
	stock[code] = {"ammo": weapon.magazine, "reserve": weapon.reserve if limited_ammo else -1}

func respawn(at: Vector3, settings: Dictionary) -> void:
	position = at
	velocity = Vector3.ZERO
	yaw = 0.0 if team == 0 else PI
	pitch = 0.0
	clear_input()
	status = "up"
	hp = 100
	bleed = 0.0
	knocked_by = ""
	revive_target = ""
	reviver = ""
	progress = 0.0
	hurt_delay = 0.0
	reload_left = 0.0
	delay = 0.0
	bloom = 0.0
	walls = settings.walls if settings.throwables else -1
	grenades = settings.grenades if settings.throwables else -1
	for code in stock:
		var spec: Weapon = Catalog.get_weapon(code)
		stock[code].ammo = spec.magazine
		stock[code].reserve = spec.reserve if limited_ammo else -1
	collision_layer = 2
	collision_mask = 3
	hits.collision_layer = 4
	_pose(false)

func accept(data: Dictionary, live: bool) -> void:
	var axis = data.get("move", Vector2.ZERO)
	var y = data.get("yaw", yaw)
	var p = data.get("pitch", pitch)
	if not axis is Vector2 or not axis.is_finite() or absf(axis.x) > 2.0 or absf(axis.y) > 2.0:
		return
	if not (y is float or y is int) or not (p is float or p is int):
		return
	if not is_finite(y) or not is_finite(p) or absf(y) > 1000000.0:
		return
	yaw = wrapf(y, -PI, PI)
	pitch = clampf(p, -1.5, 1.5)
	if not live:
		return
	input_age = 0.0
	move = axis.limit_length()
	_trigger_held = _held(data, "fire")
	_trigger_pressed = _trigger_pressed or _trigger_held
	ads = _held(data, "ads")
	sprint = _held(data, "sprint")
	duck = _held(data, "crouch")
	helping = _held(data, "revive")
	# One-shot actions must survive a second input arriving before the next tick.
	jump = jump or _held(data, "jump")
	reload_pressed = reload_pressed or _held(data, "reload")
	wall = wall or _held(data, "wall")
	grenade = grenade or _held(data, "grenade")

func _held(data: Dictionary, key: String) -> bool:
	return data.get(key) is bool and data[key]

func consume_actions() -> void:
	_trigger_pressed = false
	jump = false
	reload_pressed = false
	wall = false
	grenade = false

func clear_input() -> void:
	move = Vector2.ZERO
	_trigger_held = false
	ads = false
	sprint = false
	duck = false
	helping = false
	consume_actions()

func eye() -> Vector3:
	return position + Vector3.UP * eye_height

func _pose(low: bool) -> void:
	crouched = low
	eye_height = 0.48 if status == "down" else (1.04 if low else 1.58)
	var height := eye_height + 0.27
	hull.shape.height = height
	hull.position.y = height * 0.5
	torso.shape.size = Vector3(0.57, height - 0.43, 1.15 if status == "down" else 0.5)
	torso.position.y = (height - 0.43) * 0.5
	head.position.y = height - 0.215
	head.position.z = -0.5 if status == "down" else -0.06

func _can_stand() -> bool:
	_clearance.transform.origin = position + Vector3.UP * 0.935
	return get_world_3d().direct_space_state.intersect_shape(_clearance, 1).is_empty()

func tick(delta: float) -> bool:
	input_age += delta
	if input_age > INPUT_TIMEOUT:
		clear_input()
	hurt_delay = maxf(0.0, hurt_delay - delta)
	bloom = move_toward(bloom, 0.0, 0.07 * delta)
	rotation.y = yaw
	# Carry fractional fire intervals across ticks, but never bank idle time.
	delay = delay - delta if delay > 0.0 else 0.0
	if reload_left > 0.0:
		reload_left = maxf(0.0, reload_left - delta)
		if reload_left == 0.0:
			var clip: Dictionary = stock[weapon.id]
			var count := weapon.magazine - int(clip.ammo)
			if limited_ammo:
				count = mini(count, clip.reserve)
				clip.reserve -= count
			clip.ammo += count
	if status == "up" and crouched != duck and (duck or _can_stand()):
		_pose(duck)
	var speed := 4.8
	if status == "down":
		speed = 1.25
	elif crouched or ads:
		speed = 2.8
	elif sprint and not firing:
		speed = 7.1
	var motion := Vector3(move.x, 0.0, -move.y).rotated(Vector3.UP, yaw) * speed
	velocity.x = motion.x
	velocity.z = motion.z
	var jumped := jump and is_on_floor() and status == "up" and not crouched
	velocity.y = 6.3 if jumped else velocity.y - 17.5 * delta
	move_and_slide()
	return jumped

func knock(source: String) -> void:
	status = "down"
	hp = 100
	bleed = 22.0
	knocked_by = source
	hurt_delay = 0.0
	reload_left = 0.0
	_pose(true)

func recover() -> void:
	status = "up"
	hp = 40
	bleed = 0.0
	knocked_by = ""
	delay = 0.3
	_pose(true)

func eliminate() -> void:
	hp = 0
	status = "out"
	reload_left = 0.0
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	hits.collision_layer = 0
	clear_input()

func snapshot() -> Dictionary:
	var clip: Dictionary = stock[weapon.id]
	return {
		"pos": position, "yaw": yaw, "pitch": pitch, "team": team, "hp": hp,
		"status": status, "crouch": crouched, "weapon": weapon.id,
		"ammo": clip.ammo, "reserve": clip.reserve, "reload": reload_left,
		"inventory": stock.keys(), "coins": coins, "walls": walls, "grenades": grenades,
		"revive": progress, "kills": kills,
	}
