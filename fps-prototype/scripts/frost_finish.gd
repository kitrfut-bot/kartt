extends RefCounted
## Per-instance finish. Only the unpainted ornament geometry is shared between views.

const Painter := preload("res://scripts/viewmodel_mesh.gd")
const FROST := preload("res://art/viewmodels/frost.gdshader")

# Forward, height, half-width and radius in the painter's local units.
const CRESTS := {
	&"pistol": Vector4(23, -0.1, 3.7, 4.0),
	&"smg": Vector4(27, -0.5, 4.5, 5.0),
	&"rifle": Vector4(24, -0.6, 4.3, 5.4),
	&"sniper": Vector4(34, -2.6, 4.9, 6.5),
	&"m590": Vector4(22, -0.4, 4.7, 5.4),
	&"m1887": Vector4(22, -0.1, 5.6, 5.5),
	&"mag7": Vector4(21, -0.4, 4.4, 5.2),
}
const CROWNS := {
	&"pistol": Vector4(40, 0.4, 3.6, 2.6),
	&"smg": Vector4(51, 0.0, 4.1, 3.4),
	&"rifle": Vector4(64, 0.4, 3.8, 4.3),
	&"sniper": Vector4(73, -0.6, 4.5, 5.0),
	&"m590": Vector4(72, -0.6, 3.0, 4.0),
	&"m1887": Vector4(57, 0.0, 5.3, 3.7),
	&"mag7": Vector4(54, 0.0, 3.7, 3.3),
}
# Ornament channels: palette stop, luminosity, snowflake mask.
const INK := Color(0.04, 0, 0)
const INDIGO := Color(0.24, 0.05, 0)
const ICE := Color(0.53, 0.24, 0)
const AURORA := Color(0.72, 0.6, 0)
const IVORY := Color(1, 0.35, 0)
const SEAL := Color(0.12, 0.0, 1)

static var _ornaments: Dictionary[String, ArrayMesh] = {}

static func apply(model: MeshInstance3D, kind: StringName, level: int, accent: Color, foreground := false) -> void:
	if level < 1 or not CRESTS.has(kind):
		return
	var crest: Vector4 = CRESTS[kind]
	var finish := ShaderMaterial.new()
	finish.shader = FROST
	finish.set_shader_parameter("accent", accent)
	finish.set_shader_parameter("level", level)
	finish.set_shader_parameter("foreground", foreground)
	finish.set_shader_parameter("crest", Vector3(crest.x, crest.y, crest.w))
	model.material_override = finish
	var action := model.get_node_or_null("Action") as MeshInstance3D
	if action:
		action.material_override = finish
	if level < 2:
		return
	var key := "%s:%d" % [kind, level]
	if not _ornaments.has(key):
		var art := Painter.new()
		for side in [-1.0, 1.0]:
			_carve(art, side, crest, CROWNS[kind], level)
		_ornaments[key] = art.bake()
	var ornament := MeshInstance3D.new()
	ornament.name = "IceCrest"
	ornament.mesh = _ornaments[key]
	ornament.material_override = finish
	ornament.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(ornament)

static func _carve(art: Painter, side: float, p: Vector4, q: Vector4, level: int) -> void:
	var foot := Vector3(p.z * side, p.y, -p.x)
	var rise := Vector3.RIGHT * side * p.w
	art.rod(foot - rise * 0.27, foot + rise * 0.16, p.w, p.w * 1.08, INK, 6)
	art.rod(foot + rise * 0.16, foot + rise * 0.26, p.w * 1.08, p.w, IVORY, 6)
	art.rod(foot + rise * 0.26, foot + rise * 0.30, p.w * 0.96, p.w * 0.90, SEAL, 6)
	if level >= 3:
		_shard(art, side, p, Vector2(0.5, 0.25), Vector2(2.9, 0.75), 0.28)
		_shard(art, side, p, Vector2(-0.5, -0.25), Vector2(-2.7, -0.55), 0.35)
	if level >= 4:
		_shard(art, side, p, Vector2(-0.4, 0.05), Vector2(-3.5, 0.65), 0.48)
		_shard(art, side, p, Vector2(0.65, -0.18), Vector2(2.3, -0.75), 0.33)
	if level >= 5:
		_shard(art, side, q, Vector2(0, -0.2), Vector2(-2.4, 1.35), 0.48)
		_shard(art, side, q, Vector2(0, 0), Vector2(-2.8, -0.35), 0.39)
	if level >= 6:
		_shard(art, side, p, Vector2(-0.3, 0.35), Vector2(-3.9, 1.6), 0.51)
		_shard(art, side, p, Vector2(-0.35, -0.48), Vector2(-2.3, -1.38), 0.32)
		_shard(art, side, q, Vector2(-0.3, 0), Vector2(-1.9, -1.65), 0.36)
	if level >= 7:
		_shard(art, side, p, Vector2(-0.35, 0.52), Vector2(-3.05, 2.35), 0.47)
		_shard(art, side, p, Vector2(0, 0.65), Vector2(-1.2, 1.95), 0.31)
		_shard(art, side, q, Vector2(-0.25, 0.35), Vector2(-1.5, 2.08), 0.37)
		_shard(art, side, q, Vector2(-0.3, -0.38), Vector2(0.65, 0.12), 0.49)

# Asymmetric octahedra with a bright leading edge and a dark recessed underside.
static func _shard(art: Painter, side: float, p: Vector4, start: Vector2, tip: Vector2, width: float) -> void:
	var axis := start.direction_to(tip)
	var across := Vector2(-axis.y, axis.x) * signf(axis.x) * width
	var base := Vector3(side * p.z, p.y, -p.x)
	var rim := PackedVector3Array()
	for offset: Vector2 in [start, start.lerp(tip, 0.41) + across, tip, start.lerp(tip, 0.33) - across]:
		rim.append(base + Vector3(side * 0.06, offset.y, -offset.x) * p.w)
	var ridge := start.lerp(tip, 0.43) + across * 0.20
	var apex := base + Vector3(side * (0.19 + width * 0.4), ridge.y, -ridge.x) * p.w
	var back := base + Vector3(-side * 0.15, ridge.y, -ridge.x) * p.w
	var tints := [ICE, IVORY, AURORA, INDIGO]
	for i in 4:
		var a := rim[i]
		var b := rim[(i + 1) % 4]
		if side * axis.x > 0:
			a = rim[(i + 1) % 4]
			b = rim[i]
		art.face([a, b, apex], tints[i], 1.0)
		art.face([b, a, back], INDIGO if i < 2 else INK, 1.0)
