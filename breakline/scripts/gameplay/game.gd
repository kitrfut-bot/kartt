extends Node3D

const Controls := preload("res://scripts/player/client_controls.gd")
const Runner := preload("res://scenes/players/runner.tscn")
const Wall := preload("res://scenes/weapons/wall.tscn")
const Grenade := preload("res://scenes/weapons/grenade.tscn")
const HUD := preload("res://scripts/ui/hud.gd")
const View := preload("res://scripts/player/client_camera.gd")
const FRAME_INTERVAL := 1.0 / 30.0

@onready var _camera: View = $Camera
@onready var _hud: HUD = $Overlay/HUD
@onready var _audio := get_node_or_null("/root/Sound")
var _controls := Controls.new()
var _id: String
var _state := {}
var _runners := {}
var _steps := {}
var _walls: Array[Node3D] = []
var _grenades: Array[Node3D] = []
var _until_send := 0.0
var _watching := ""
var _captured := false

func _ready() -> void:
	_id = Net.profile.id
	$Arena.build(Net.room.settings.map,false)
	_camera.controls = _controls
	_camera.prefs = Net.prefs
	_controls.look.connect(_camera.look)
	_controls.action.connect(_action)
	_hud.local_id = _id
	_hud.settings = Net.room.settings
	_hud.camera = _camera
	_hud.controls = _controls
	_hud.fpp = Net.prefs.fpp
	for player in Net.room.players:
		_hud.names[player.id] = player.name
	Net.received.connect(_receive)
	Net.effect.connect(_effect)
	if not Net.snapshot.is_empty():
		_receive(Net.snapshot)

func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_controls.clear()
		_capture(false)
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and not _state.is_empty():
		_action("menu")

func _capture(active: bool) -> void:
	_captured = active and not OS.has_feature("mobile") and not DisplayServer.is_touchscreen_available() and DisplayServer.get_name()!="headless"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _captured else Input.MOUSE_MODE_VISIBLE

func _receive(state: Dictionary) -> void:
	if not state.players.has(_id):
		return
	var own: Dictionary = state.players[_id]
	var reset: bool = _state.is_empty() or _state.round != state.round
	var old_menu := _hud.menu
	var status_changed: bool = not reset and _state.players[_id].status != own.status
	_state = state
	_hud.update_state(state,own,reset)
	if reset or status_changed or old_menu != _hud.menu:
		_controls.clear()
		if reset:
			_camera.reset(own)
			_watching = ""
		if _hud.menu != "" or own.status=="out":
			_capture(false)
	if state.phase in ["result","final"] and _captured:
		_capture(false)
	for id in _runners.keys():
		if not state.players.has(id):
			_runners[id].queue_free()
			_runners.erase(id)
			_steps.erase(id)
	for id in state.players:
		var player: Dictionary = state.players[id]
		if not _runners.has(id):
			var runner := Runner.instantiate()
			runner.setup(player.team,player.weapon)
			add_child(runner)
			_runners[id] = runner
			_steps[id] = 0.0
		var avatar: Node3D = _runners[id]
		if reset or avatar.position.distance_squared_to(player.pos)>9.0:
			avatar.position = player.pos
			avatar.rotation.y = player.yaw
		avatar.equip(player.weapon)
	if own.status == "out":
		var alive := _allies()
		_hud.can_cycle = alive.size() > 1
		if not _watching in alive:
			_watching = alive.front() if not alive.is_empty() else ""
	_hud.spectator = _watching
	_equipment(state.walls,state.grenades)
	_hud.can_revive = false
	if own.status=="up":
		for ally in state.players.values():
			if ally.team == own.team and ally.status == "down" and own.pos.distance_to(ally.pos) <= 2.5:
				var eye: Vector3 = own.pos + Vector3.UP * (1.04 if own.crouch else 1.58)
				var ray := PhysicsRayQueryParameters3D.create(eye,ally.pos+Vector3.UP*0.48,1)
				if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
					_hud.can_revive = true
					break

func _allies() -> Array:
	var team := []
	for id in _state.players:
		var player: Dictionary = _state.players[id]
		if id != _id and player.team == _hud.player.team and player.status != "out":
			team.append(id)
	return team

func _equipment(walls: Array, grenades: Array) -> void:
	while _walls.size() > walls.size():
		_walls.pop_back().queue_free()
	while _walls.size() < walls.size():
		var body := StaticBody3D.new()
		var collider := CollisionShape3D.new()
		var bounds := BoxShape3D.new()
		bounds.size = Vector3(3.4,2.3,0.4)
		collider.shape = bounds
		collider.position.y = bounds.size.y * 0.5
		body.add_child(collider)
		body.add_child(Wall.instantiate())
		add_child(body)
		_walls.append(body)
	for i in walls.size():
		_walls[i].position = walls[i].pos
		_walls[i].rotation.y = walls[i].yaw
	while _grenades.size() > grenades.size():
		_grenades.pop_back().queue_free()
	while _grenades.size() < grenades.size():
		var obj := Grenade.instantiate()
		obj.position = grenades[_grenades.size()]
		add_child(obj)
		_grenades.append(obj)

func _effect(event: Dictionary) -> void:
	if not is_inside_tree():
		return
	if _runners.has(event.id):
		match event.type:
			"shot":
				_runners[event.id].fire()
			"reload":
				_runners[event.id].reload_weapon()
	if event.id == _id:
		_camera.effect(event)
	_hud.effect(event)

func _physics_process(delta: float) -> void:
	if _state.is_empty() or _state.phase not in ["live","buy"] or _hud.player.status=="out":
		return
	_until_send -= delta
	if _until_send <= 0:
		_until_send = maxf(0.0,_until_send + FRAME_INTERVAL)
		var aim := _camera.aim_angles(_hud.player,_state.players)
		Net.input_frame(_controls.frame(aim.x,aim.y))

func _process(delta: float) -> void:
	if _state.is_empty() or delta<=0:
		return
	var focus := _id if _watching=="" else _watching
	var follow_speed := 0.0
	_hud.tags.clear()
	for id in _state.players:
		var avatar: Node3D = _runners[id]
		var player: Dictionary = _state.players[id]
		var before := avatar.position
		avatar.position = before.lerp(player.pos,1.0-exp(-delta*(32.0 if id==_id else 23.0)))
		var travelled := Vector2(avatar.position.x-before.x,avatar.position.z-before.z).length()
		var speed := travelled / delta
		var local: bool = id == _id and _watching == ""
		avatar.rotation.y = _camera.yaw if local else lerp_angle(avatar.rotation.y,player.yaw,1.0-exp(-delta*25))
		avatar.animate(speed,player.crouch,player.status,_camera.pitch if local else player.pitch)
		avatar.visible = true
		if id == focus:
			follow_speed = speed
		elif player.team == _hud.player.team and player.status != "out":
			var height := 1.04 if player.status=="down" else (1.65 if player.crouch else 2.2)
			_hud.tags[id] = avatar.position + Vector3.UP * height
		if player.status=="up" and absf(avatar.position.y-before.y)<0.035:
			_steps[id] += travelled
			if _steps[id] > 1.83:
				_steps[id] = 0
				if _audio:
					_audio.play_at("step",avatar.position)
	for i in _grenades.size():
		var pos: Vector3 = _state.grenades[i]
		_grenades[i].position = _grenades[i].position.lerp(pos,1.0-exp(-delta*36))
		_grenades[i].rotate_x(delta*7)
	_camera.track(delta,_runners[focus],_state.players[focus],_state,_hud.settings.head_only,_watching!="",follow_speed)

func _menu(value: String) -> void:
	_controls.clear()
	_hud.menu = value
	_capture(value=="" and _hud.player.status!="out" and _state.phase in ["buy","live"])

func _action(key: String) -> void:
	if _state.is_empty():
		return
	if _audio and (_hud.menu != "" or key in ["menu","view","buy"]):
		_audio.ui()
	var player := _hud.player
	match key:
		"menu":
			_menu("pause" if _hud.menu=="" else "")
		"exit":
			_menu("leave")
		"cancel":
			_menu("pause")
		"leave":
			Net.command("leave")
		"buy", "close":
			if _state.phase == "buy":
				_menu("" if _hud.menu=="buy" else "buy")
		"confirm":
			Net.command("switch" if _hud.selected in player.inventory else "match_buy",{"id":_hud.selected})
		"view":
			Net.prefs.fpp = not Net.prefs.fpp
			_hud.fpp = Net.prefs.fpp
			Net.save_prefs()
		"next":
			var team := _allies()
			if not team.is_empty():
				_watching = team[(team.find(_watching)+1)%team.size()]
				_hud.spectator = _watching
		_:
			if key.begins_with("choose:"):
				_hud.selected = key.trim_prefix("choose:")
			elif key == "switch" or key.begins_with("slot"):
				var slot := 0
				if key == "switch":
					slot = (player.inventory.find(player.weapon)+1)%player.inventory.size()
				else:
					slot = int(key.trim_prefix("slot"))
				if slot < player.inventory.size() and player.inventory[slot]!=player.weapon:
					Net.command("switch",{"id":player.inventory[slot]})

func _input(event: InputEvent) -> void:
	if _state.is_empty():
		return
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			_controls.press(event.index,_hud.at(event.position),event.position)
		else:
			_controls.release(event.index)
	elif event is InputEventScreenDrag:
		_controls.drag(event.index,event.position,event.relative)
	elif event is InputEventKey:
		_controls.keyboard(event,_hud.menu!="")
	elif event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton:
			if _captured:
				_controls.mouse(event.button_index,event.pressed)
			elif event.button_index==MOUSE_BUTTON_LEFT:
				if event.pressed:
					var key := _hud.at(event.position)
					if key=="look":
						_capture(true)
					else:
						_controls.press(-1,key,event.position)
				else:
					_controls.release(-1)
		elif event is InputEventMouseMotion:
			if _captured:
				_camera.look(event.relative)
			else:
				_controls.drag(-1,event.position,event.relative)
