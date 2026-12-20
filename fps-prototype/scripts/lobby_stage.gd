extends TextureRect

const INSPECT_PERIOD := 5.0

@onready var _portrait: SubViewport = $Portrait
var _actor: LobbyOperator
var _time := 0.0
@onready var _camera: Camera3D = $Portrait/Camera
@onready var _normal_view := _camera.transform
@onready var _normal_size := _camera.size
@onready var _key: DirectionalLight3D = $Portrait/Key
@onready var _key_energy := _key.light_energy
@onready var _ambient := _camera.environment.ambient_light_energy

func _ready() -> void:
	if "--server" in OS.get_cmdline_user_args() or OS.has_feature("dedicated_server"):
		set_process(false)
		return
	texture = _portrait.get_texture()
	_actor = LobbyOperator.new(Combatant.TEAM_BLUE)
	_actor.name = "Operator"
	_actor.rotation.y = PI
	_portrait.add_child(_actor)
	_actor.set_character(Settings.character)
	Settings.quality_changed.connect(_quality)
	_quality()

func _quality() -> void:
	_portrait.size = Vector2i(Vector2(960, 960) * Settings.SCALES[Settings.quality])
	_portrait.msaa_3d = Viewport.MSAA_2X if Settings.quality >= 2 else Viewport.MSAA_DISABLED

func show_weapon(id: StringName, level: int) -> void:
	_actor.unarmed = id == &""
	_actor.equip(&"rifle" if _actor.unarmed else id, level)
	_actor.pose(_time)

func preview(id: StringName) -> void:
	show()
	set_process(true)
	_actor.set_character(id)
	_actor.rotation.y = PI
	_actor.portrait_preview = id != &"ranger"
	_actor.unarmed = true
	_actor.pose(_time)
	_camera.size = 0.74
	_camera.position = Vector3(0.0, 1.58, 5.0)
	_key.light_energy = 1.05
	_camera.environment.ambient_light_energy = 0.60
	_camera.rotation = Vector3.ZERO

func turn(amount: float) -> void:
	_actor.rotation.y += amount

func close_preview() -> void:
	_actor.portrait_preview = false
	_key.light_energy = _key_energy
	_camera.environment.ambient_light_energy = _ambient
	_camera.transform = _normal_view
	_camera.size = _normal_size
	_actor.rotation.y = PI
	_actor.set_character(Settings.character)

func _process(delta: float) -> void:
	_time += delta
	_actor.pose(_time)
	queue_redraw()

func _draw() -> void:
	for i in 26:
		var t := fposmod(_time * (0.07 + 0.016 * (i % 4)) + i * 0.618, 1.0)
		var pos := Vector2(size.x * fposmod(i * 0.417, 1.0) + 110 * t, size.y * (1.08 - 0.57 * t))
		var tint := Color(1.0, 0.67, 0.26, 0.82 * sin(PI * t))
		draw_line(pos, pos + Vector2(0.8, -1.2) * (1 + i % 3), tint, 1.8, true)

# Same kit, hands, props and limb solver as the player's third-person avatar.
class LobbyOperator extends "res://scripts/squad_operator.gd":
	var portrait_preview := false

	func pose(time: float) -> void:
		var phase := fposmod(time, INSPECT_PERIOD)
		var inspect := 0.0 if unarmed else smoothstep(0.0, 0.60, phase) * (1.0 - smoothstep(0.92, 1.65, phase))
		var breath := sin(time * 1.65)
		var sway := sin(time * 0.71)
		var torso := Transform3D(Basis.from_euler(Vector3(-0.03, -0.36 + sway * 0.04, -0.03)),
				Vector3(-0.016 + sway * 0.012, 0.88 + breath * 0.006, 0))
		rig.set_bone_pose(_chest, torso)
		var look := Vector3(0.066 + breath * 0.018 - inspect * 0.30,
				sin(time * 0.85) * 0.12 + inspect * 0.15, sway * 0.025)
		# Preserve the illustration’s front projection until the player rotates the preview.
		var head := Transform3D(Basis.IDENTITY if portrait_preview else Basis.from_euler(look), torso * Vector3(0, 0.729, -0.027))
		_pose_head(head)

		var angles := Vector3(0.32 + 0.20 * inspect + 0.01 * breath, 1.46 + 0.15 * inspect, 0.07 + 0.42 * inspect)
		var trigger := Vector3(0.09 if _pistol else 0.16, 0.23 + 0.10 * inspect, -0.35)
		var grip := Transform3D(Basis.from_euler(angles), torso.origin + trigger)
		if unarmed:
			_hide_prop(torso.origin)
		else:
			var scale_factor := 0.84 if _kind == &"sniper" else 0.93
			_shotgun.transform = grip.translated_local(PROP_ORIGIN).scaled_local(Vector3.ONE * scale_factor)
			_shotgun.show()
			Settings.Evo.recharge(_shotgun, inspect)

		for i in 2:
			var side := 2.0 * i - 1.0
			var shoulder := torso * Vector3(side * 0.214, 0.492, 0)
			var hold := Vector3(0, -0.048, 0.018)
			if i == 0:
				hold = Vector3(-0.023, -0.069, -0.034) if _pistol else Vector3(0, -0.048, -0.303)
			var hand := grip.translated_local(hold)
			if unarmed:
				hand = torso.translated_local(Vector3(side * 0.30, -0.106, -0.115 + sway * 0.012))
				hand.basis = hand.basis.rotated(Vector3.RIGHT, -1.18)
			_arm(i, shoulder, hand, Vector3(side * 0.6, -1, 0.42))

			var hip := torso.origin + Vector3(side * 0.108, -0.034, 0)
			var ankle := Vector3(side * 0.213, 0.104, side * 0.119)
			var knee := _bend(hip, ankle, Vector3(side * 0.3, 0, -1), 0.389)
			_leg(i, hip, knee, ankle, Vector3(0, -side * 0.12, 0))
