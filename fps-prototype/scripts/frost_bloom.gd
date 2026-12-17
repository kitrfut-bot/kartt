extends MeshInstance3D
## One shared mesh; per-burst shader parameters keep overlapping finishes independent.

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;

uniform vec4 tint;
uniform float age;
varying float alpha;

void vertex() {
	float t = clamp((age - UV.y) / (1.0 - UV.y), 0.0, 1.0);
	float rise = 1.0 - pow(1.0 - min(t * 3.6, 1.0), 3.0);
	float melt = smoothstep(0.42, 1.0, t);
	alpha = smoothstep(0.0, 0.09, t) * (1.0 - melt);
	if (UV.x < 0.5) {
		VERTEX.xz *= 0.32 + 0.68 * rise + 0.24 * melt;
		VERTEX.y *= 0.02 + rise * (1.0 - 0.9 * melt);
		VERTEX.y += 0.65 * melt;
	} else if (UV.x < 1.5) {
		VERTEX.xz *= 0.1 + 1.15 * (1.0 - pow(1.0 - t, 3.0));
		alpha *= 1.0 - smoothstep(0.3, 0.7, t);
	} else {
		VERTEX.xz *= 0.35 + 0.85 * rise + 0.3 * t;
		VERTEX.y += 1.3 * t;
	}
}

void fragment() {
	vec3 col = mix(vec3(0.015, 0.09, 0.24), tint.rgb, COLOR.r);
	col = mix(col, vec3(0.94, 1.0, 1.0), COLOR.g);
	ALBEDO = OUTPUT_IS_SRGB ? col : pow(col, vec3(2.2));
	ALPHA = COLOR.b * alpha;
}
"""

static var _mesh: ArrayMesh
static var _shader: Shader

static func spawn(parent: Node, point: Vector3, tint: Color, final: bool) -> void:
	if not _mesh:
		_mesh = _build()
		_shader = Shader.new()
		_shader.code = SHADER
	var bloom := new()
	bloom.name = "FrostBloom"
	bloom.mesh = _mesh
	bloom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bloom.custom_aabb = AABB(Vector3(-2, 0, -2), Vector3(4, 4, 4))
	var material := ShaderMaterial.new()
	material.shader = _shader
	material.set_shader_parameter("tint", tint)
	bloom.material_override = material
	parent.add_child(bloom)
	bloom.global_position = point
	bloom.scale = Vector3.ONE * (1.22 if final else 0.86)
	var tween := bloom.create_tween()
	tween.tween_method(func(t: float): material.set_shader_parameter("age", t), 0.0, 1.0, 1.65 if final else 1.02)
	tween.tween_callback(bloom.queue_free)

static func _build() -> ArrayMesh:
	var art := SurfaceTool.new()
	art.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var v := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0)
		var base := v * (0.12 + 0.04 * (i % 3))
		var peak := v * (0.54 + 0.2 * (i % 4)) + Vector3.UP * (2.2 - (i % 4) * 0.41)
		_crystal(art, base, peak, 0.175, 0.0, (i % 4) * 0.034)
	for i in 30:
		var v := Vector3.FORWARD.rotated(Vector3.UP, 2.4 * i)
		var p := v * (0.6 + 0.12 * (i % 7)) + Vector3.UP * (0.32 + 0.14 * (i % 11))
		_crystal(art, p, p + v * 0.08 + Vector3.UP * 0.18, 0.034, 2.0, (i % 6) * 0.045)
	for i in 48:
		var a := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 48.0)
		var b := a.rotated(Vector3.UP, TAU / 48.0)
		art.set_uv(Vector2(1, 0))
		art.set_color(Color(1, 0.55, 0.94))
		for point in [a, b, a * 0.96, b, b * 0.96, a * 0.96]:
			art.add_vertex(point + Vector3.UP * 0.07)
	return art.commit()

static func _crystal(art: SurfaceTool, base: Vector3, tip: Vector3, width: float, kind: float, delay: float) -> void:
	art.set_uv(Vector2(kind, delay))
	var center := base.lerp(tip, 0.61)
	for i in 4:
		var a := center + Vector3.FORWARD.rotated(Vector3.UP, i * PI / 2) * width
		var b := center + Vector3.FORWARD.rotated(Vector3.UP, (i + 1) * PI / 2) * width
		for end in [base, tip]:
			art.set_color(Color(1, 1, 1) if end == tip else Color(0.21, 0, 0.3))
			art.add_vertex(end)
			art.set_color(Color(0.98, 0.65 if i % 2 else 0.0, 0.94))
			art.add_vertex(a)
			art.set_color(Color(0.25 + i * 0.2, 0.08, 0.86))
			art.add_vertex(b)
