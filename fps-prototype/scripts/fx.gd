extends Node
## Two batches: brief highlights and airborne dust and a rolling sheet of surface marks.

const BUDGET := [40, 64, 96, 136, 176]
const SPARK_SCALE := [0.4, 0.7, 1.0, 1.25, 1.6]
const MAX_HOLES := 48
const MARK_COUNT := [12, 20, 28, 36, MAX_HOLES]
const PARTICLES := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;

uniform sampler2D dust : filter_linear;
varying vec4 sprite;

void vertex() {
	sprite = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float radius = mix(p.y, length(p), sprite.x);
	float envelope = 1.0 - smoothstep(0.52, 1.0, p.x);
	float edge = max(1.0 - radius, 0.0);
	float core = smoothstep(0.72, 0.96, edge);
	if (sprite.z > 0.5) {
		// Two braided ribbons with a travelling white core and diamond glints.
		float u = UV.x;
		float y = UV.y * 2.0 - 1.0;
		float wave = sin(u * 29.0 - sprite.w * 10.0);
		float ribbon = abs(p.y - abs(wave) * 0.47);
		float twist = 1.0 - smoothstep(0.02, 0.12, ribbon);
		float diamond = abs(fract(7.0 * u - sprite.w * 1.6) - 0.5) * 4.0 + abs(y - wave * 0.48);
		float glint = 1.0 - smoothstep(0.0, 0.32, diamond);
		float streak = 1.0 - smoothstep(0.015, 0.16, p.y);
		ALBEDO = mix(COLOR.rgb, vec3(0.94, 1.0, 1.0), max(glint, streak * 0.85));
		ALPHA = COLOR.a * smoothstep(0.0, 0.09, u) * (1.0 - smoothstep(0.85, 1.0, u))
			* min(1.0, streak + twist * 0.76 + glint + 0.26 * edge);
	} else if (sprite.y > 0.5) {
		ALBEDO = COLOR.rgb;
		ALPHA = texture(dust, UV).r * COLOR.a;
	} else {
		ALBEDO = mix(COLOR.rgb, vec3(1.0, 0.92, 0.72), core * 0.8);
		ALPHA = COLOR.a * envelope * edge;
	}
}
"""

enum Kind { TRAIL, SPARK, FLASH, DUST, FROST }

class Streak:
	var kind: Kind
	var pos: Vector3
	var direction: Vector3
	var tint: Color
	var width: float
	var age: float
	var lifetime: float

var _rng := RandomNumberGenerator.new()
var _slots: Array[Streak] = []
var _active := 0
var _next_mark := 0
var _light: MultiMesh
var _marks: MultiMesh

func _ready() -> void:
	var shader := Shader.new()
	shader.code = PARTICLES
	var glow := ShaderMaterial.new()
	glow.shader = shader
	glow.set_shader_parameter("dust", preload("res://art/field/dust.png"))
	_light = _batch(glow, true)
	_marks = _batch(_chip_material(), false)
	for i in BUDGET.max():
		_slots.append(Streak.new())
	Settings.quality_changed.connect(_update_quality)
	_update_quality()

func _batch(material: Material, transient: bool) -> MultiMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = material
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = transient
	batch.use_custom_data = transient
	batch.mesh = quad
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(node)
	return batch

func _update_quality() -> void:
	_light.instance_count = BUDGET[Settings.quality]
	_marks.instance_count = MARK_COUNT[Settings.quality]
	_light.visible_instance_count = 0
	_marks.visible_instance_count = 0
	_active = 0
	_next_mark = 0
	set_process(false)

func _emit(kind: Kind, pos: Vector3, dir: Vector3, color: Color, width: float, life: float) -> void:
	if _active == _light.instance_count:
		return
	var s := _slots[_active]
	_active += 1
	s.kind = kind
	s.pos = pos
	s.direction = dir
	s.tint = color
	s.width = width
	s.age = 0.0
	s.lifetime = life
	set_process(true)

func tracer(from: Vector3, to: Vector3, color := Color(1.0, 0.85, 0.5), width := 0.014, life := 0.06) -> void:
	if from.distance_squared_to(to) > 0.36:
		_emit(Kind.TRAIL, from, to - from, Color(color, 0.64), width * 2.4, life)

func frost_trail(start: Vector3, end: Vector3, tint: Color) -> void:
	if start.distance_squared_to(end) > 0.36:
		_emit(Kind.FROST, start, end - start, tint, 0.14, 0.22)

func flash(pos: Vector3, color: Color) -> void:
	_emit(Kind.FLASH, pos, Vector3.ZERO, color, 0.29, 0.063)

func impact(pos: Vector3, normal: Vector3, color := Color(1.0, 0.8, 0.4), amount := 8) -> void:
	var origin := pos + normal * 0.036
	var dust := Color("b5a287bb") if color.g > 0.25 else Color("574d43aa")
	_emit(Kind.DUST, origin, normal * 0.26 + Vector3.UP * 0.37, dust, 0.62, 0.52)
	var count := roundi(amount * SPARK_SCALE[Settings.quality] * 0.65)
	for i in count:
		var scatter := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()
		var dir := (normal * 0.9 + scatter).normalized() * _rng.randf_range(1.8, 5.0)
		var tint := dust.lerp(color, _rng.randf_range(0.0, 0.54))
		_emit(Kind.SPARK, origin, dir, tint, _rng.randf_range(0.027, 0.062), _rng.randf_range(0.12, 0.31))

func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var view := camera.global_transform if camera else Transform3D.IDENTITY
	var i := 0
	while i < _active:
		var s := _slots[i]
		if s.age >= s.lifetime:
			_active -= 1
			_slots[i] = _slots[_active]
			_slots[_active] = s
			continue
		var fade := 1.0 - s.age / s.lifetime
		var basis := view.basis
		var pos := s.pos
		if s.kind == Kind.DUST:
			basis = basis.scaled(Vector3.ONE * s.width * (1.25 - 0.93 * fade))
			s.pos += s.direction * delta
		elif s.kind == Kind.FLASH:
			basis = basis.scaled(Vector3.ONE * s.width * (1.4 - 0.45 * fade))
		else:
			var line := s.direction
			if s.kind == Kind.SPARK:
				line *= 0.039 * fade
				s.pos += s.direction * delta
				s.direction.y -= 9.8 * delta
			elif s.kind == Kind.FROST:
				var travelled := 1.0 - fade * fade
				pos += line * travelled
				line *= minf(1.0 - travelled, 0.64)
			else:
				line *= 0.24 * fade
				pos += s.direction * (1.0 - fade)
			pos += line * 0.5
			var across := line.cross(view.origin - pos).normalized()
			if across.is_zero_approx():
				across = view.basis.y
			basis = Basis(line, across * s.width, line.cross(across).normalized())
		_light.set_instance_transform(i, Transform3D(basis, pos))
		_light.set_instance_color(i, Color(s.tint, fade * s.tint.a))
		_light.set_instance_custom_data(i, Color(float(s.kind == Kind.FLASH), float(s.kind == Kind.DUST),
			float(s.kind == Kind.FROST), 1.0 - fade))
		s.age += delta
		i += 1
	_light.visible_instance_count = _active
	if not _active:
		set_process(false)

func bullet_hole(pos: Vector3, normal: Vector3) -> void:
	var up := Vector3.UP if absf(normal.y) < 0.99 else Vector3.RIGHT
	var basis := Basis.looking_at(-normal, up).rotated(normal, _rng.randf_range(0, TAU))
	basis = basis.scaled(Vector3.ONE * _rng.randf_range(0.114, 0.169))
	_marks.set_instance_transform(_next_mark, Transform3D(basis, pos + normal * 0.008))
	_marks.visible_instance_count = maxi(_marks.visible_instance_count, _next_mark + 1)
	_next_mark = (_next_mark + 1) % _marks.instance_count

func _chip_material() -> StandardMaterial3D:
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var p := Vector2(x - 31.5, y - 31.5) / 32.0
			var r := p.length() + 0.046 * sin(p.angle() * 11.0) + _rng.randf_range(-0.08, 0.08)
			var c := Color("10131b") if r < 0.42 else Color("a28d70")
			c.a = 1.0 - smoothstep(0.34, 0.84, r)
			if r > 0.58:
				c = Color(0.16, 0.14, 0.12, 0.5 * (1.0 - smoothstep(0.52, 0.92, r)))
			image.set_pixel(x, y, c)
	image.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = ImageTexture.create_from_image(image)
	return mat
