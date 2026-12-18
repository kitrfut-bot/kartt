extends MeshInstance3D
## A cached mesh per finish; one draw and an independent clock per elimination.

const Evo := preload("res://scripts/frost_evo.gd")

enum Motion { BOLT, WAVE, BEAT, ORBIT, ECLIPSE, JET, CINDER, WING, BIRD, PETAL, FLOAT, SPIKE, GEM, RING }

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;

uniform float age;
varying float alpha;

mat2 turn(float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
}

void vertex() {
	int motion = int(UV.x + 0.5);
	float t = clamp((age - UV.y) / (1.0 - UV.y), 0.0, 1.0);
	float rise = 1.0 - pow(1.0 - min(t * 3.6, 1.0), 3.0);
	float fade = smoothstep(0.5, 1.0, t);
	alpha = smoothstep(0.0, 0.07, t) * (1.0 - fade);
	if (motion == {BOLT}) {
		float flash = floor(t * 18.0);
		VERTEX.x += 0.085 * sin(flash * 3.7 + VERTEX.y * 5.0);
		VERTEX.y += (1.0 - rise) * 1.8;
		alpha *= 0.86 + 0.14 * cos(flash * 2.4);
	} else if (motion == {WAVE}) {
		float pulse = fract(2.5 * t);
		VERTEX.xy *= 0.8 + pulse * 0.53;
		alpha *= sin(pulse * PI);
	} else if (motion == {BEAT}) {
		VERTEX.y *= rise * (0.68 + 0.32 * sin(t * 31.0 + UV.y * 88.0));
	} else if (motion == {ORBIT}) {
		VERTEX.xy = turn(t * 2.7) * VERTEX.xy * rise;
	} else if (motion == {ECLIPSE}) {
		VERTEX.xy *= rise * (1.0 - fade);
	} else if (motion == {JET}) {
		VERTEX.y *= rise * (1.0 - fade) * (0.87 + 0.13 * sin(t * 32.0 + VERTEX.x * 7.0));
		VERTEX.xz *= rise + t * 0.3;
		VERTEX.x += 0.035 * VERTEX.y * sin(t * 27.0 + VERTEX.y * 8.0);
	} else if (motion == {CINDER}) {
		VERTEX.xz *= t * 1.8;
		VERTEX.y *= 4.0 * t * (1.0 - t);
	} else if (motion == {WING} || motion == {BIRD}) {
		if (motion == {WING}) {
			float flap = (1.0 - rise) * 0.88 + 0.19 * sin(t * 12.0);
			VERTEX.xy = turn(sign(VERTEX.x) * flap) * VERTEX.xy;
		}
		VERTEX.y += t * 1.2 - 0.42;
	} else if (motion == {PETAL}) {
		VERTEX.xz *= rise + 0.45 * t;
		VERTEX.y = VERTEX.y * (1.0 - 0.47 * t) + 0.4 * t;
	} else if (motion == {FLOAT}) {
		VERTEX.xz = turn(t * 2.6) * VERTEX.xz * (0.35 + rise * 0.65);
		VERTEX.y += 1.1 * t;
	} else if (motion == {SPIKE}) {
		VERTEX.xz *= 0.32 + 0.68 * rise + 0.24 * fade;
		VERTEX.y *= rise * (1.0 - 0.9 * fade);
	} else if (motion == {GEM}) {
		VERTEX.xz = turn(t * 5.0) * VERTEX.xz;
		VERTEX *= rise;
		VERTEX.y += 0.75 * t;
	} else if (motion == {RING}) {
		VERTEX.xz *= 1.0 - pow(1.0 - t, 3.0);
	}
	if (motion == {WAVE} || motion == {BEAT} || motion == {ORBIT} || motion == {ECLIPSE}
			|| motion == {WING} || motion == {BIRD} || motion == {GEM}) {
		VERTEX.y += 1.15;
	}
}

void fragment() {
	ALBEDO = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	ALPHA = COLOR.a * alpha;
}
"""

static var _meshes := [{}, {}]
static var _shader: Shader

static func spawn(parent: Node, point: Vector3, id: StringName, final: bool) -> void:
	if not _shader:
		_shader = Shader.new()
		_shader.code = SHADER.format(Motion)
	var meshes: Dictionary = _meshes[int(final)]
	if not meshes.has(id):
		meshes[id] = _build(id, final)
	var bloom := new()
	bloom.name = "FrostBloom"
	bloom.mesh = meshes[id]
	bloom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bloom.custom_aabb = AABB(Vector3(-2, -0.5, -2), Vector3(4, 5, 4))
	var material := ShaderMaterial.new()
	material.shader = _shader
	bloom.material_override = material
	parent.add_child(bloom)
	bloom.global_position = point
	var camera := bloom.get_viewport().get_camera_3d()
	if camera:
		var eye := camera.global_position - point
		bloom.rotation.y = atan2(eye.x, eye.z)
	bloom.scale = Vector3.ONE * (1.22 if final else 0.86)
	var tween := bloom.create_tween()
	tween.tween_method(func(t: float): material.set_shader_parameter("age", t), 0.0, 1.0, 1.65 if final else 1.02)
	tween.tween_callback(bloom.queue_free)

static func _build(id: StringName, final: bool) -> ArrayMesh:
	var art := Burst.new()
	art.begin(Mesh.PRIMITIVE_TRIANGLES)
	art.hue = Evo.effect_color(id)
	match id:
		&"rifle": art.lightning(final)
		&"smg": art.sonic(final)
		&"sniper": art.eclipse(final)
		&"m590": art.volcano(final)
		&"m1887": art.firebird(final)
		&"mag7": art.lotus(final)
		&"pistol": art.ice(final)
	return art.commit()

class Burst extends SurfaceTool:
	var hue: Color

	func motion(kind: Motion, delay := 0.0) -> void:
		set_uv(Vector2(kind, delay))

	func tri(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
		set_color(ca)
		add_vertex(a)
		set_color(cb)
		add_vertex(b)
		set_color(cc)
		add_vertex(c)

	func halo(center: Vector3, size: float, color: Color) -> void:
		var edge := Color(color, 0.0)
		for i in 24:
			var ray := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 24) * size
			tri(center, center + ray, center + ray.rotated(Vector3.BACK, TAU / 24), color, edge, edge)

	func blade(base: Vector3, tip: Vector3, span: Vector3, shade: Color, waist := 0.55) -> void:
		var mid := base.lerp(tip, waist)
		for side: float in [-1.0, 1.0]:
			var edge := mid + span * side
			var rim := hue if side > 0 else shade
			var glint := Color.WHITE if side > 0 else hue
			tri(base, edge, mid, shade, rim, glint)
			tri(tip, mid, edge, hue, glint, rim)

	func streak(a: Vector3, b: Vector3, width: float) -> void:
		var span := (b - a).cross(Vector3.BACK).normalized() * width
		var rim := hue * hue * hue
		for side: float in [-1.0, 1.0]:
			var edge := span * side
			tri(a, b, a + edge, Color.WHITE, Color.WHITE, rim)
			tri(b, a + edge, b + edge, Color.WHITE, rim, rim)

	func arc(radius: Vector2, width: float, start := 0.0, sweep := TAU, floor_ring := false) -> void:
		var steps := ceili(sweep * 8.0)
		var a := Vector2.from_angle(start) * radius
		for i in steps:
			var b := Vector2.from_angle(start + sweep * (i + 1) / steps) * radius
			var p := Vector3(a.x, 0.07, a.y) if floor_ring else Vector3(a.x, a.y, 0)
			var q := Vector3(b.x, 0.07, b.y) if floor_ring else Vector3(b.x, b.y, 0)
			tri(p, q, p * width, hue * hue, hue * hue, Color.WHITE)
			tri(q, p * width, q * width, hue * hue, Color.WHITE, Color.WHITE)
			a = b

	func spark(p: Vector3, size: float) -> void:
		for axis in [Vector3.UP, Vector3.RIGHT]:
			blade(p - axis * size, p + axis * size, axis.cross(Vector3.BACK) * size * 0.18, hue, 0.5)

	func lightning(final: bool) -> void:
		motion(Motion.BOLT)
		halo(Vector3.UP * 1.25, 1.16, Color("008affb9"))
		if final:
			motion(Motion.RING, 0.14)
			arc(Vector2.ONE * 1.45, 0.95, 0, TAU, true)
			motion(Motion.BOLT, 0.14)
			for side: float in [-1.0, 1.0]:
				var fork := Vector3(0.55 * side, 1.08, 0)
				streak(Vector3(1.2 * side, 2.3, 0), fork, 0.075)
				streak(fork, Vector3(0.86 * side, 1.18, 0), 0.065)
				streak(Vector3(0.86 * side, 1.18, 0), Vector3.ZERO, 0.065)
				spark(fork, 0.23)
		motion(Motion.BOLT)
		var a := Vector3(-0.35, 1.17, 0)
		var b := Vector3(0.32, 1.31, 0)
		var top := Vector3(0.44, 2.65, 0)
		var impact := Vector3(-0.24, 0.04, 0)
		var blue := Color("0086ed")
		for side: float in [-1.0, 1.0]:
			var edge := Vector3(0.22, 0.16, 0) * side
			tri(top, a, a + edge, hue, Color.WHITE, blue)
			tri(a, b, a + edge, Color.WHITE, Color.WHITE, blue)
			tri(b, b + edge, a + edge, Color.WHITE, blue, blue)
			tri(impact, b, b + edge, hue, Color.WHITE, blue)
			var branch := Vector3(-0.5 * side, 1.86 + side * 0.26, 0)
			streak(branch, a if side > 0 else b, 0.044)
			streak(branch, branch + Vector3(-0.55 * side, -0.24, 0), 0.035)
		halo(impact, 0.58, hue)
		spark(Vector3(-0.2, 0.18, 0), 0.42)

	func sonic(final: bool) -> void:
		motion(Motion.ECLIPSE)
		halo(Vector3.ZERO, 1.18, Color("003e4ce1"))
		if final:
			motion(Motion.ORBIT, 0.1)
			arc(Vector2.ONE * 1.02, 0.96)
			for i in 32:
				var ray := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 32)
				streak(ray * 1.08, ray * (1.18 + (i % 3) * 0.09), 0.047)
		for i in 2:
			motion(Motion.WAVE, i * 0.17)
			for angle: float in [0.0, PI]:
				arc(Vector2.ONE * 1.12, 0.95, angle - 0.74, 1.48)
		for i in range(-5, 6):
			motion(Motion.BEAT, absi(i) * 0.025)
			var center := Vector3.RIGHT * (0.136 * i)
			var h: Vector3 = Vector3.UP * [0.92, 0.48, 0.73, 0.55, 0.38, 0.24][absi(i)]
			streak(center - h, center + h, 0.052)
			streak(center + h * 1.09, center + h * 1.17, 0.052)
			streak(center - h * 1.09, center - h * 1.17, 0.052)

	func eclipse(final: bool) -> void:
		motion(Motion.ORBIT)
		halo(Vector3.ZERO, 1.26, Color("6f1bfcda"))
		arc(Vector2(1.15, 0.38), 0.91, 0, PI)
		spark(Vector3.RIGHT * 1.15, 0.18)
		if final:
			arc(Vector2(0.44, 1.32), 0.93)
			spark(Vector3.DOWN * 1.32, 0.2)
			for i in 16:
				var ray := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 16)
				blade(ray * 0.52, ray * (1.13 if i % 4 == 0 else 0.79), ray.cross(Vector3.BACK) * 0.065, hue)
		motion(Motion.ECLIPSE, 0.05)
		for i in 48:
			var rim := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 48) * 0.55
			tri(Vector3.ZERO, rim, rim.rotated(Vector3.BACK, TAU / 48), Color("0c0521"), Color("421383"), Color("421383"))
		arc(Vector2.ONE * 0.61, 0.89)
		spark(Vector3(0.45, 0.4, 0), 0.25)
		motion(Motion.ORBIT)
		arc(Vector2(1.15, 0.38), 0.88, PI, PI)

	func volcano(final: bool) -> void:
		var gold := Color("ffde57")
		var lava := Color("c30800")
		motion(Motion.JET)
		halo(Vector3.UP * 0.82, 1.3, Color("ff3200cc"))
		if final:
			motion(Motion.RING, 0.11)
			arc(Vector2.ONE * 1.6, 0.9, 0, TAU, true)
			for i in 13:
				motion(Motion.SPIKE, 0.12 + (i % 3) * 0.04)
				var ray := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 13)
				var top := ray * 1.38 + Vector3.UP * (0.58 + i % 3 * 0.29)
				var side := ray.cross(Vector3.UP) * 0.34
				tri(ray * 0.4, top, top - side, lava, Color("2b111a"), hue)
				tri(ray * 0.4, top, top + side, hue, Color("2b111a"), Color("4b1116"))
		for i in range(-4, 5):
			motion(Motion.JET, absi(i) * 0.028)
			var height := 2.53 - absi(i) * 0.37 + (i % 2) * 0.21
			var p := Vector3.ZERO
			var edge := Vector3.RIGHT * 0.22
			for j in range(1, 9):
				var t := j / 8.0
				var q := Vector3(i * 0.315 * t, height * t * (2.3 - 1.35 * t), 0)
				var next := Vector3.RIGHT * (0.22 * (1.0 - t))
				tri(p - edge, q - next, p + edge, lava, hue, gold)
				tri(q - next, p + edge, q + next, hue, gold, gold)
				p = q
				edge = next
		for i in 31:
			motion(Motion.CINDER, (i % 7) * 0.046)
			var p := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * (0.6 + 0.11 * (i % 5))
			p.y = 1.0 + 0.21 * (i % 8)
			var tip := p + p.normalized() * 0.22
			tri(p - Vector3.RIGHT * 0.055, p + Vector3.RIGHT * 0.055, tip, lava, gold, hue)

	func firebird(final: bool) -> void:
		var flame := Color("e74400")
		motion(Motion.BIRD)
		halo(Vector3.ZERO, 1.25, Color("ff7500cb"))
		for side: float in [-1.0, 1.0]:
			for i in 6:
				motion(Motion.WING, i * 0.018)
				var tip := Vector3(side * (1.54 - i * 0.13), 1.0 - i * 0.26, -0.1 * i)
				blade(Vector3(side * 0.04, -0.12, 0), tip, Vector3.UP * 0.17, flame, 0.62)
		motion(Motion.BIRD)
		if final:
			for i in range(-2, 3):
				blade(Vector3.ZERO, Vector3(i * 0.27, -1.27 + absi(i) * 0.25, 0), Vector3.RIGHT * 0.1, flame)
			blade(Vector3.DOWN * 0.55, Vector3.UP * 0.5, Vector3.RIGHT * 0.21, flame)
			var crest := Vector3(-0.24, 0.7, 0)
			var beak := Vector3(0.29, 0.37, 0)
			tri(crest, Vector3(0.18, 0.49, 0), beak, flame, hue, Color.WHITE)
			tri(crest, Vector3(0, 0.06, 0), beak, flame, Color.WHITE, hue)
			tri(Vector3(0, 0.47, 0), Vector3(0.14, 0.46, 0), Vector3(0.1, 0.42, 0), flame, flame, flame)
		else:
			spark(Vector3.DOWN * 0.07, 0.36)

	func lotus(final: bool) -> void:
		var rose := Color("be0d68")
		motion(Motion.PETAL)
		halo(Vector3.UP * 1.0, 1.44, Color("ff2288ba"))
		if final:
			motion(Motion.ECLIPSE, 0.16)
			for i in 12:
				arc(Vector2.ONE * 1.15, 0.96, i * TAU / 12, 0.43)
		for layer in 3:
			for i in 8:
				motion(Motion.PETAL, (2 - layer) * 0.065)
				var ray := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8 + layer * PI / 8)
				var tip := ray * (1.23 - layer * 0.45) + Vector3.UP * (0.75 + layer * 0.69)
				blade(Vector3.UP * 0.14, tip, ray.cross(Vector3.UP) * (0.4 - layer * 0.07), rose, 0.6)
		if final:
			motion(Motion.FLOAT, 0.14)
			for i in 16:
				var ray := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
				var p := ray * 1.2 + Vector3.UP * (0.21 + (i % 6) * 0.28)
				blade(p, p + ray * 0.32 + Vector3.UP * 0.2, ray.cross(Vector3.UP) * 0.13, rose)
			spark(Vector3.UP * 1.92, 0.36)

	func ice(final: bool) -> void:
		var frost := Color("2677e8")
		motion(Motion.SPIKE)
		halo(Vector3.UP, 1.25, Color("42aeffb3"))
		for i in 12:
			motion(Motion.SPIKE, (i % 4) * 0.034)
			var ray := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12)
			var peak := ray * (0.54 + 0.2 * (i % 4)) + Vector3.UP * (2.2 - (i % 4) * 0.41)
			if final:
				peak.y *= 0.45
			blade(ray * 0.12, peak, ray.cross(Vector3.UP) * 0.19, frost)
		for i in 22:
			motion(Motion.FLOAT, (i % 6) * 0.045)
			var p := Vector3.RIGHT.rotated(Vector3.UP, 2.4 * i) * (0.75 + 0.1 * (i % 6))
			p.y = 0.32 + 0.14 * (i % 11)
			spark(p, 0.1)
		if final:
			motion(Motion.GEM, 0.13)
			for i in 8:
				var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8) * 0.69
				var b := a.rotated(Vector3.UP, TAU / 8)
				var c := a * 0.56 + Vector3.UP * 0.35
				var d := b * 0.56 + Vector3.UP * 0.35
				tri(a, b, Vector3.DOWN * 0.71, Color.WHITE, frost, hue)
				tri(a, b, c, hue, Color.WHITE, frost)
				tri(b, c, d, frost, hue, Color.WHITE)
				tri(c, d, Vector3.UP * 0.35, hue, Color.WHITE, frost)
