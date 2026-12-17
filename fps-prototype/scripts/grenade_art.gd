extends "res://scripts/viewmodel_mesh.gd"
## Bake the shell once. Only the foreground model uses the viewmodel depth bias.

const GOLD := Color("f4b3397b")
const ENAMEL := Color("8e93577b")
const ALLOY := Color("abb0a7ab")

static var _shell: ArrayMesh
static var _pull: ArrayMesh
static var _world: StandardMaterial3D

static func shell(foreground := false) -> MeshInstance3D:
	if not _shell:
		var art := new()
		art._body()
		_shell = art.bake()
		_world = StandardMaterial3D.new()
		_world.vertex_color_use_as_albedo = true
		_world.vertex_color_is_srgb = true
	var model := MeshInstance3D.new()
	model.mesh = _shell
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not foreground:
		model.material_override = _world
	return model

static func pull() -> MeshInstance3D:
	if not _pull:
		var art := new()
		art.rod(Vector3(-3, 0, 0), Vector3(1.9, 0, 0), 0.22, 0.22, ALLOY, 6)
		for i in 16:
			var a := Vector3.LEFT.rotated(Vector3.BACK, TAU * i / 16.0)
			var b := Vector3.LEFT.rotated(Vector3.BACK, TAU * (i + 1) / 16.0)
			art.rod(Vector3.LEFT * 4.9 + a * 1.9, Vector3.LEFT * 4.9 + b * 1.9, 0.22, 0.22, ALLOY, 6)
		_pull = art.bake()
	var model := MeshInstance3D.new()
	model.mesh = _pull
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return model

func _body() -> void:
	var profile := [Vector2(2.2, -5.0), Vector2(3.62, -3.8), Vector2(4.36, -1.7),
		Vector2(4.34, 0.58), Vector2(3.84, 2.8), Vector2(2.64, 4.45)]
	for j in range(profile.size() - 1):
		var low: Vector2 = profile[j]
		var high: Vector2 = profile[j + 1]
		rod(Vector3.UP * low.y, Vector3.UP * high.y, low.x - 0.25, high.x - 0.25, GRAPHITE)
		for i in 12:
			var angle := TAU * i / 12.0
			var inner := _tile(low, high, angle, 0.015, -0.23)
			var outer := _tile(low, high, angle, 0.052, 0.12)
			bridge(inner, outer, MOSS, 0.8)
			face(outer, ENAMEL if (i + j * 2) % 7 == 0 else OLIVE, 0.35)
	rod(Vector3.UP * 4.39, Vector3.UP * 5.05, 2.61, 2.22, GOLD)
	rod(Vector3.UP * 5.05, Vector3.UP * 5.56, 2.22, 1.95, CARBON)
	block(-1.56, 1.58, 5.54, 7.42, 3.6, STEEL, 0.32)
	block(-1.94, 1.87, 7.25, 7.82, 5.66, ALLOY, 0.12, 0.0, 0.82)
	rod(Vector3(3.36, 7.37, 0), Vector3(5.43, 2.51, 0), 0.48, 0.42, STEEL, 8, 3.0)
	block(-1.44, 1.44, -1.75, 2.79, 0.7, STEEL, 0.12, 0.0, 5.4)
	band(-1.92, -1.47, 6.44, 0.58, ALLOY)
	band(-1.99, -1.87, 6.44, 0.29, GRAPHITE)

func _tile(low: Vector2, high: Vector2, angle: float, inset: float, depth: float) -> PackedVector3Array:
	var a := low.lerp(high, inset * 1.8)
	var b := high.lerp(low, inset * 1.8)
	var right := Vector3.BACK.rotated(Vector3.UP, angle + PI / 12.0 - inset)
	var left := Vector3.BACK.rotated(Vector3.UP, angle - PI / 12.0 + inset)
	return [left * (a.x + depth) + Vector3.UP * a.y, right * (a.x + depth) + Vector3.UP * a.y,
		right * (b.x + depth) + Vector3.UP * b.y, left * (b.x + depth) + Vector3.UP * b.y]
