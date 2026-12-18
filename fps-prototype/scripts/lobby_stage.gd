extends TextureRect

const Art := preload("res://scripts/viewmodel_art.gd")
const Gloves := preload("res://scripts/viewmodel_gloves.gd")
const INSPECT_PERIOD := 5.0

# The model's vertex colours contain the baked lighting, including the visor reflection.
const FINISH := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform bool scarf;
uniform bool bent;
varying float arm_y;
void vertex() {
	arm_y = VERTEX.y;
	if (scarf) {
		VERTEX.y += 0.024 * VERTEX.x * sin(TIME * 3.5 - VERTEX.x * 2.4);
	}
}
void fragment() {
	if (bent && arm_y < -2.78) { discard; }
	ALBEDO = COLOR.rgb;
}
"""

@onready var _portrait: SubViewport = $Portrait
@onready var _actor: Node3D = $Portrait/Operator
@onready var _head: Node3D = $Portrait/Operator/Head
@onready var _scarf: MeshInstance3D = $Portrait/Operator/Ribbon
@onready var _left: MeshInstance3D = $Portrait/Operator/Left
@onready var _right: MeshInstance3D = $Portrait/Operator/Right

var _trigger_arm := MeshInstance3D.new()
var _support_arm := MeshInstance3D.new()
var _time := 0.0
var _gun: MeshInstance3D
var _id := &""
var _level := 0
var _reach := Vector3.ZERO
var _grip := Vector3.ZERO

func _ready() -> void:
	if "--server" in OS.get_cmdline_user_args() or OS.has_feature("dedicated_server"):
		set_process(false)
		return
	texture = _portrait.get_texture()
	var finish := ShaderMaterial.new()
	finish.shader = Shader.new()
	finish.shader.code = FINISH
	for part: MeshInstance3D in _actor.get_children():
		part.material_override = finish
	_scarf.material_override = finish.duplicate()
	_scarf.material_override.set_shader_parameter(&"scarf", true)
	for arm in [_left, _right]:
		arm.material_override = finish.duplicate()
	_trigger_arm.mesh = _gauntlet()
	_support_arm.mesh = _trigger_arm.mesh
	_actor.add_child(_trigger_arm)
	_actor.add_child(_support_arm)
	_trigger_arm.hide()
	_support_arm.hide()
	Settings.quality_changed.connect(_quality)
	_quality()

func _quality() -> void:
	_portrait.size = Vector2i(Vector2(960, 720) * Settings.SCALES[Settings.quality])
	_portrait.msaa_3d = Viewport.MSAA_2X if Settings.quality >= 2 else Viewport.MSAA_DISABLED

func show_weapon(id: StringName, level: int) -> void:
	if id == _id and level == _level:
		return
	if _gun:
		_gun.hide()
		_gun.queue_free()
		_gun = null
	_id = id
	_level = level
	_time = 0.0
	for arm in [_left, _right]:
		arm.material_override.set_shader_parameter("bent", id != &"")
	_trigger_arm.visible = id != &""
	_support_arm.visible = id != &""
	if id == &"":
		return
	_gun = Art.body(id)
	Settings.Evo.apply(_gun, id, level)
	_actor.add_child(_gun)
	var grip := Gloves.glove(&"right", true)
	grip.position.z = 0.03 if id == &"pistol" else (0.02 if id == &"smg" else 0.0)
	var support := Gloves.glove(&"compact" if id == &"pistol" else &"left", true)
	support.position = WeaponController.HAND_OFFSETS.get(id, Vector3.ZERO)
	_gun.add_child(grip)
	_gun.add_child(support)
	_grip = grip.position + Vector3(0.07, -0.13, -0.036)
	_reach = support.position + Vector3(-0.13, -0.13, -0.405)
	_pose_gun(0.0, 0.0)

# The supplied portrait has rigid arms. Replace just the forearms while holding a gun.
func _gauntlet() -> ArrayMesh:
	var art := preload("res://scripts/viewmodel_mesh.gd").new()
	var shell := Color("34456199")
	var joint := Color("1d273a44")
	art.rod(Vector3.BACK * 12, Vector3.FORWARD * 101, 60, 34, joint, 10)
	art.rod(Vector3.BACK * 8, Vector3.FORWARD * 16, 61, 65, shell, 10)
	art.rod(Vector3.FORWARD * 21, Vector3.FORWARD * 64, 60, 51, shell, 10)
	art.rod(Vector3.FORWARD * 64, Vector3.FORWARD * 69, 51, 46, Color("65799599"), 10)
	art.rod(Vector3.FORWARD * 74, Vector3.FORWARD * 81, 46, 44, Color("ff89234d"), 10)
	art.rod(Vector3.FORWARD * 82, Vector3.FORWARD * 95, 44, 42, joint, 10)
	return art.bake()

func _bend(arm: MeshInstance3D, elbow: Vector3, target: Vector3) -> void:
	var reach := target - elbow
	var basis := Basis.looking_at(reach, Vector3.UP).scaled_local(Vector3(1, 1, reach.length()))
	arm.transform = Transform3D(basis, elbow)

func _pose_gun(inspect: float, breath: float) -> void:
	var tilt := 0.24 + 0.22 * inspect + breath * 0.013
	var turn := -PI / 2 + 0.09 - 0.18 * inspect
	var pose := Basis(Vector3.BACK, tilt) * Basis(Vector3.UP, turn) * Basis(Vector3.FORWARD, -0.17 - inspect * 0.42)
	var scale_factor := 4.20 if _id == &"sniper" else (5.10 if _id == &"rifle" else 5.65)
	var pivot := Vector3(-0.24, -4.43 + 0.34 * inspect + breath * 0.047, 2.52)
	var center := Vector3(0, 0, -0.19 if _id == &"pistol" else -0.345)
	_gun.basis = pose.scaled(Vector3.ONE * scale_factor)
	_gun.position = pivot - _gun.basis * center
	_bend(_trigger_arm, Vector3(-1.96, -5.41, -0.14), _gun.transform * _grip)
	_bend(_support_arm, Vector3(2.04, -5.41, 0.89), _gun.transform * _reach)
	Settings.Evo.recharge(_gun, inspect)

func _process(delta: float) -> void:
	_time += delta
	var breath := sin(_time * 1.65)
	_actor.position.y = 0.033 * breath
	_actor.rotation.y = sin(_time * 0.71) * 0.043
	_head.rotation.y = sin(_time * 0.85) * 0.15 + sin(_time * 1.51) * 0.04
	_head.rotation.x = sin(_time * 1.47) * 0.039
	_head.rotation.z = cos(_time * 0.72) * 0.037
	_left.rotation.z = breath * -0.012
	_right.rotation.z = breath * 0.018
	if _gun:
		var phase := fposmod(_time, INSPECT_PERIOD)
		var inspect := smoothstep(0.0, 0.60, phase) * (1.0 - smoothstep(0.92, 1.65, phase))
		_head.rotation.x += inspect * 0.21
		_head.rotation.y -= inspect * 0.16
		_pose_gun(inspect, breath)
	_scarf.rotation.z = sin(_time * 2.5) * 0.042 + sin(_time * 4.8) * 0.024
	queue_redraw()

func _draw() -> void:
	for i in 26:
		var t := fposmod(_time * (0.07 + 0.016 * (i % 4)) + i * 0.618, 1.0)
		var pos := Vector2(size.x * fposmod(i * 0.417, 1.0) + 110 * t, size.y * (1.08 - 0.57 * t))
		var tint := Color(1.0, 0.67, 0.26, 0.82 * sin(PI * t))
		draw_line(pos, pos + Vector2(0.8, -1.2) * (1 + i % 3), tint, 1.8, true)
