extends Node3D

const Catalog = preload("res://scripts/weapons/catalog.gd")
const Kit = preload("res://scripts/player/runner_kit.gd")

var _team := 0
var _weapon_id := "ump"
var _weapon: Node3D
var _outfit: Node3D
var _body: MeshInstance3D
var _head: MeshInstance3D
var _belt: MeshInstance3D
var _limbs: Array[Dictionary] = []

var _status := "up"
var _speed := 0.0
var _crouch := false
var _pitch := 0.0
var _time := 0.0
var _step := 0.0
var _run := 0.0
var _duck := 0.0
var _down := 0.0
var _out := 0.0


func _ready() -> void:
	_dress()
	equip(_weapon_id)
	_pose()


func setup(team: int, weapon_id: String) -> void:
	if team != _team:
		_team = team
		if is_node_ready():
			_dress()
	equip(weapon_id)
	if is_node_ready():
		_pose()


func _dress() -> void:
	if _outfit:
		_outfit.free()
		_limbs.clear()
	_outfit = Node3D.new()
	add_child(_outfit)
	var kit := Kit.new(_team)
	_body = kit.make(_outfit, "jacket")
	_belt = kit.make(_outfit, "belt")
	_head = kit.make(_outfit, "hood")
	for s in [-1,1]:
		var armature := {}
		for part in ["thigh", "shin", "shoe", "sleeve", "cuff", "glove"]:
			armature[part] = kit.make(_outfit, part, s)
		_limbs.append(armature)


func equip(id: String) -> void:
	if id == _weapon_id and _weapon:
		return
	_weapon_id = id if Catalog.get_weapon(id) else "ump"
	if not is_inside_tree():
		return
	if _weapon:
		_weapon.free()
	_weapon = Catalog.model(_weapon_id)
	add_child(_weapon)


func fire() -> void:
	if _weapon:
		_weapon.fire()


func reload_weapon() -> void:
	if _weapon:
		_weapon.reload_weapon()


func animate(speed: float, crouch: bool, status: String, pitch: float) -> void:
	_speed = clampf(speed, 0, 10)
	_crouch = crouch
	_pitch = clampf(pitch, -1.45, 1.45)
	_status = status


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_step = fmod(_step + _speed * delta * 2.98, TAU)
	_run = move_toward(_run, minf(_speed / 4.5, 1), delta * 8)
	_duck = move_toward(_duck, float(_crouch), delta * 7)
	_down = move_toward(_down, float(_status in ["down", "out"]), delta * 4)
	_out = move_toward(_out, float(_status == "out"), delta * 3)
	_pose()


func _pose() -> void:
	var lobby := _status == "lobby"
	var breath := sin(_time * 2.25)
	var weight := sin(_time * .82)
	var stand := 1.0 - _down
	var strafe := .021 * cos(_step) * _run
	var bob := .007 * breath - _run * (.056 + .034 * cos(2 * _step))
	var hip := Vector3(strafe, .927 + bob - .505 * _duck, .16 * _duck + .075 * _run)
	if lobby:
		hip += Vector3(-.039+.014*weight,-.014,.015)
	hip = hip.lerp(Vector3(strafe,.303-.155*_out,.59),_down)
	_belt.position = hip
	_belt.rotation = Vector3(-_down*.8,strafe*3,.071 if lobby else 0.0)
	_body.position = hip
	_body.rotation = Vector3(
		lerpf(-.065-.14*_run-.2*_duck,-1.27-.25*_out,_down),
		.13+.042*weight if lobby else -.295*stand+strafe*5,
		-.059+.022*weight if lobby else -strafe*3)
	_head.position = _body.transform * Vector3(0,.733,-.004)
	_head.rotation = Vector3(_pitch*.62*stand + .018*breath - .24*_down,
		.24+.12*weight if lobby else strafe*2, -.055 if lobby else .8*_out)
	_weapon.visible = _down < .36
	if lobby:
		_weapon.position = hip + Vector3(.166, .334+.006*breath,-.29)
		_weapon.rotation = Vector3(-.49 + .029*breath,1.33+.06*weight,.14)
	else:
		var pivot := _body.transform * Vector3(.148,.453,-.052)
		_weapon.position = pivot + Basis(Vector3.RIGHT,_pitch)*Vector3(-.012,-.006,-.26)
		_weapon.rotation = Vector3(_pitch, .055, -.09)
	var grip: Transform3D = _weapon.transform * _weapon.hand_transform()
	for i in 2:
		_pose_leg(_limbs[i], i*2-1, lobby)
		_pose_arm(_limbs[i], i*2-1, grip, lobby)


func _pose_leg(rig: Dictionary, s: int, lobby: bool) -> void:
	var phase := _step if s > 0 else _step + PI
	var lift := maxf(0,cos(phase)) * _run
	var reach := .378 * _run * sin(phase)
	var start := _belt.transform * Vector3(.093*s,0,0)
	var foot := Vector3(s*(.164+.047*_duck), .11+.193*lift, .082*s+reach)
	if lobby:
		foot = Vector3(s*.207+.031,.11,s*.108)
	foot = foot.lerp(Vector3(.196*s,.207,1.27+reach),_down)
	var knee := _joint(start, foot, Vector3(.32*s,0,-1), .421)
	knee = knee.lerp(Vector3(.185*s,.147,.862+reach*.54),_down)
	_segment(rig.thigh, start, knee, .411)
	_segment(rig.shin, knee, foot, .41)
	rig.shoe.position = foot
	rig.shoe.rotation = Vector3(-lift*.47-.66*_down,
		-s*(.29 if lobby else .16) * (1.0-_run),-.44*s*_out)


func _pose_arm(rig: Dictionary, s: int, grip: Transform3D, lobby: bool) -> void:
	var start := _body.transform * Vector3(s*.223,.454,0)
	var hand: Vector3 = grip.origin if s == 1 else grip * _weapon.offhand()
	var cycle := _run * s
	var floor_hand := Vector3(s*(.257+.22*_out),.083+.103*maxf(0,cos(_step)*cycle),
		-.115+.5*_out + .274*sin(_step)*cycle)
	hand = hand.lerp(floor_hand, _down)
	var pole := Vector3(.6*s, -1, .39 if lobby else .21)
	var elbow := _joint(start, hand, pole, .295)
	elbow = elbow.lerp(Vector3(s*.304,.182,.318),_down)
	_segment(rig.sleeve, start, elbow, .294)
	_segment(rig.cuff, elbow, hand, .293)
	rig.glove.transform = Transform3D(grip.basis.slerp(Basis.IDENTITY, _down), hand)


# Equal-length two-link IK with an explicit bend direction for elbows and knees.
func _joint(start: Vector3, end: Vector3, pole: Vector3, length: float) -> Vector3:
	var axis := (end-start).normalized()
	var bend := (pole - axis * pole.dot(axis)).normalized()
	var radius := sqrt(maxf(.0001,length*length - start.distance_squared_to(end)*.25))
	return (start+end)*.5 + radius*bend


func _segment(part: Node3D, start: Vector3, end: Vector3, length: float) -> void:
	var delta := end - start
	var basis := Basis(Quaternion(Vector3.DOWN,delta.normalized()))
	basis.y *= delta.length()/length
	part.transform = Transform3D(basis,start)
