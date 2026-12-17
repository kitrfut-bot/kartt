extends MultiMeshInstance3D
## One unlit batch per blast, including its fading mark. No particle compute or decals.

const BURST := """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled;
uniform sampler2D clouds : filter_linear;
varying float kind;
void vertex() {
	kind = INSTANCE_CUSTOM.x;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float cloud = texture(clouds, UV).r;
	float edge = 1.0 - smoothstep(0.3, 1.0, length(p));
	vec3 tint = COLOR.rgb;
	float density = cloud;
	if (kind > 2.5) {
		density = edge * (0.4 + cloud * 0.6);
	} else if (kind > 1.5) {
		density = 1.0 - smoothstep(0.45, 0.9, abs(p.x) + abs(p.y) * 0.55);
	} else if (kind > 0.5) {
		tint = mix(tint, vec3(1.0, 0.94, 0.68), smoothstep(0.44, 1.0, cloud) * COLOR.a);
		density = smoothstep(0.02, 0.68, cloud) * edge;
	} else {
		tint *= 0.6 + cloud * 0.75 + p.y * 0.25;
		density = smoothstep(0.01, 0.85, cloud) * edge;
	}
	ALBEDO = tint;
	ALPHA = density * COLOR.a;
}
"""
const SOOT := Color("170f0d")
const EMBER := Color("ff5412")
const FLAME := Color("ffaf1c")
const SMOKE := Color("494543")
static var _quad: QuadMesh
var _time := 0.0
var _mark: Transform3D
var _clouds: int
var _chips: int
var _has_ground := false

func setup(center: Vector3) -> void:
	global_position = center
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _quad:
		_quad = QuadMesh.new()
		var material := ShaderMaterial.new()
		material.shader = Shader.new()
		material.shader.code = BURST
		material.set_shader_parameter("clouds", preload("res://art/field/dust.png"))
		_quad.material = material
	_clouds = 5 if Settings.quality < 2 else 8
	_chips = 12 if Settings.quality < 2 else 24
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = _quad
	multimesh.instance_count = 1 + _clouds * 2 + _chips
	custom_aabb = AABB(-Vector3.ONE * 9.0, Vector3.ONE * 18.0)
	for i in multimesh.instance_count:
		var kind := 3 if i == 0 else mini(2, (i - 1) / _clouds)
		multimesh.set_instance_custom_data(i, Color(kind, 0, 0))
	var query := PhysicsRayQueryParameters3D.create(center + Vector3.UP * 0.1, center + Vector3.DOWN * 2.2, 1)
	var ground := get_world_3d().direct_space_state.intersect_ray(query)
	if ground:
		var normal: Vector3 = ground.normal
		_has_ground = true
		var basis := Basis.looking_at(-normal, Vector3.FORWARD).scaled(Vector3.ONE * 3.6)
		_mark = Transform3D(basis, ground.position - center + normal * 0.015)
	_process(0.0)

func _sprite(i: int, pos: Vector3, basis: Basis, width: float, height: float, color: Color) -> void:
	var axes := basis.scaled_local(Vector3(width, height, 1))
	multimesh.set_instance_transform(i, Transform3D(axes, pos))
	multimesh.set_instance_color(i, color)

func _process(delta: float) -> void:
	_time += delta
	var camera := get_viewport().get_camera_3d()
	if _time > 8.0 or (not _has_ground and _time > 2.65) or not camera:
		queue_free()
		return
	if _has_ground:
		multimesh.set_instance_transform(0, _mark)
		multimesh.set_instance_color(0, Color(SOOT, 0.88 * (1.0 - smoothstep(5.0, 8.0, _time))))
	if _time > 2.65:
		multimesh.visible_instance_count = 1
		return
	var facing := camera.global_basis
	var fire := _time < 0.57
	if not fire:
		multimesh.visible_instance_count = 1 + _clouds
	var spread := 1.0 - exp(-_time * 10.0)
	for i in _clouds:
		var turn := i * 2.4
		var outward := Vector3(sin(turn), 0.2 + (i % 3) * 0.55, cos(turn))
		var pos := outward * spread * 1.3 + Vector3.UP * _time * 0.86
		var width := 2.0 + spread * 1.1 + _time * 0.62
		var opacity := 0.9 * smoothstep(0.03, 0.27, _time) * (1.0 - smoothstep(0.5, 2.65, _time))
		_sprite(i + 1, pos, facing * Basis(Vector3.BACK, turn), width, width, Color(SMOKE, opacity))
		if fire:
			var heat := 1.0 - smoothstep(0.04, 0.57, _time)
			var size := (1.35 + spread * 2.2) * (0.55 + 0.45 * heat)
			var tint := Color(EMBER.lerp(FLAME, heat * heat), heat)
			_sprite(i + 1 + _clouds, pos * 0.76, facing * Basis(Vector3.BACK, -turn), size, size, tint)
	if fire:
		for i in _chips:
			var a := i * 2.4
			var speed := 7.0 + (i % 4) * 2.6
			var pos := Vector3(sin(a), 0.35 + (i % 3) * 0.24, cos(a)) * speed * _time
			pos.y -= _time * _time * 11.0
			var tint := SOOT if i % 3 == 0 else FLAME
			tint.a = 1.0 - smoothstep(0.33, 0.57, _time)
			var local := facing.inverse() * pos
			var axes := facing * Basis(Vector3.BACK, atan2(-local.x, local.y))
			_sprite(i + 1 + _clouds * 2, pos, axes, 0.09, 0.22 + (i % 4) * 0.12, tint)
