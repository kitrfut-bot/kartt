extends "res://scripts/viewmodel_mesh.gd"
## Shared menu, first-person and squad art. Positions are in the holding pose.

const TIPS := {
	&"pistol": Vector3(0, 1.5, -43), &"smg": Vector3(0, 0, -62),
	&"rifle": Vector3(0, 1, -88), &"sniper": Vector3(0, 1, -111),
	&"m590": Vector3(0, 1, -84), &"m1887": Vector3(0, 1, -74), &"mag7": Vector3(0, 1, -65),
}
const SIGHT_LINE := {&"pistol": 6.6, &"smg": 8.2, &"rifle": 8.7, &"sniper": 11.0,
	&"m590": 7.6, &"m1887": 7.6, &"mag7": 7.6}
const BRASS := Color("cb8636b8")
const COPPER := Color("9d4915a0")
const CHERRY := Color("a8442061")
const SLATE := Color("485f69a8")
const SIGNAL := Color("ee632578")
const SAND := Color("c1b28e7b")
const LEVER_PIVOT := Vector3(0, -4.7, -26.0) * UNIT
static var _actions: Dictionary[StringName, ArrayMesh] = {}
static var _bodies: Dictionary[StringName, ArrayMesh] = {}
static var _burst: ArrayMesh

## Bare, centered, unit-length model, facing -Z. Orbit the parent around the origin.
## Orthographic camera: (-2, 0.50, -0.86), look_at(Vector3.ZERO), far = 8, keep height,
## size = maxf(1.13 / aspect, 0.98 if kind == &"pistol" else 0.51).
static func preview(kind: StringName) -> MeshInstance3D:
	var result := body(kind)
	var bounds := result.get_aabb()
	if has_action(kind):
		bounds = bounds.merge(result.get_node("Action").get_aabb())
	result.scale = Vector3.ONE / bounds.size.z
	result.position = -bounds.get_center() / bounds.size.z
	return result

static func body(kind: StringName) -> MeshInstance3D:
	if not _bodies.has(kind):
		var painter := new()
		match kind:
			&"pistol": painter._pistol()
			&"smg": painter._smg()
			&"sniper": painter._sniper()
			&"m590": painter._m590()
			&"m1887": painter._m1887()
			&"mag7": painter._mag7()
			_: painter._rifle()
		_bodies[kind] = painter.bake()
	var result := MeshInstance3D.new()
	result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	result.mesh = _bodies[kind]
	if has_action(kind):
		if not _actions.has(kind):
			var moving := new()
			if kind == &"m1887":
				moving._lever()
			else:
				moving._pump()
			_actions[kind] = moving.bake()
		var action := MeshInstance3D.new()
		action.name = "Action"
		action.mesh = _actions[kind]
		action.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		result.add_child(action)
	return result

static func has_action(kind: StringName) -> bool:
	return kind == &"m1887" or kind == &"m590"

# The two views share a pose curve. A new shot can interrupt the previous recovery.
static func action_weight(kind: StringName, shot_age: float, reload_phase: float) -> float:
	# The single-round reload starts on the same frame as the shot: one continuous stroke.
	if kind == &"m590" and reload_phase > 0.0:
		return smoothstep(0.055, 0.44, reload_phase) - smoothstep(0.5, 0.89, reload_phase)
	var shot := smoothstep(0.022, 0.125, shot_age) - smoothstep(0.125, 0.233, shot_age)
	var reload := smoothstep(0.52, 0.72, reload_phase) - smoothstep(0.74, 0.94, reload_phase)
	return maxf(shot, reload)

static func pose_action(model: Node3D, kind: StringName, weight: float) -> Transform3D:
	var pose := Transform3D.IDENTITY
	if kind == &"m1887":
		pose.basis = Basis(Vector3.RIGHT, 0.98 * weight)
		pose.origin = LEVER_PIVOT - pose.basis * LEVER_PIVOT
	else:
		pose.origin.z = 0.112 * weight
	model.get_node("Action").transform = pose
	return pose

static func tip(kind: StringName) -> Vector3:
	return TIPS.get(kind, TIPS[&"rifle"]) * UNIT

static func sight_height(kind: StringName) -> float:
	return SIGHT_LINE.get(kind, SIGHT_LINE[&"rifle"]) * UNIT

func _pistol() -> void:
	_handle(13, LEATHER)
	panel([Vector2(9, -5), Vector2(25, -5.2), Vector2(40.7, -3.7),
			Vector2(41.4, -0.7), Vector2(7, -0.7)], 6.8, CARBON, 0.45)
	block(8.0, 42.4, -1.0, 4.62, 7.2, STEEL, 0.54)
	block(7.92, 42.32, 0.08, 3.19, 7.23, BLUE, 0.19)
	block(9.0, 41.85, 4.48, 4.76, 3.8, BLUE, 0.09)
	block(23.5, 31.0, 2.15, 4.85, 4.8, INK, 0.32)
	block(24.1, 30.9, 2.75, 4.91, 4.25, STEEL, 0.35)
	for start in [10.1, 35.8]:
		for i in 6:
			var f: float = start + i * 0.82
			block(f, f + 0.38, -0.12, 3.66, 7.34, INK, 0.06, 0.8)
	block(7.55, 8.16, -0.42, 3.52, 4.65, CARBON, 0.24)
	for i in 5:
		block(7.44, 7.64, 0.1 + i * 0.57, 0.31 + i * 0.57, 3.9, INK)
	block(13.0, 19.3, -3.2, -2.3, 7.4, STEEL, 0.22)
	_stud(22, -2.75, 3.4)
	band(42.2, 42.86, 1.5, 2.25, BLUE)
	band(42.86, 43, 1.5, 1.50, INK)
	_notch(10, 40, 6.6)

func _smg() -> void:
	_handle(15, GRAPHITE)
	# Open outline with a rubber heel and a rounded charcoal spine.
	block(-18.3, -14.4, -10.6, 2.9, 5.1, RUBBER, 0.77, 0.9)
	block(-15.3, 10.1, 0.1, 2.86, 5.45, GRAPHITE, 0.62)
	block(-14.18, 2.77, 2.72, 3.15, 3.96, CARBON, 0.18)
	block(2.9, 7.68, -0.33, 3.22, 5.79, CARBON, 0.41)
	block(-16.5, -13.4, -9.7, 1.25, 4.5, CARBON, 0.57, 22)
	block(7.3, 11.7, -4.1, 3.7, 7.55, RUBBER, 0.72)
	panel([Vector2(9, -3.6), Vector2(26, -6), Vector2(48, -5),
			Vector2(51, -3.1), Vector2(51, 3.5), Vector2(9, 3.5)], 8.3, GRAPHITE, 0.85)
	block(11.4, 50, 0.2, 4.67, 8.68, CARBON, 0.54)
	block(13, 47.5, -0.4, 0.24, 8.6, INK, 0.17)
	block(14.5, 36.5, 1.2, 3.28, 8.81, INK, 0.45)
	block(15.6, 24, 1.44, 3.15, 8.94, STEEL, 0.32)
	block(11.8, 48.2, 4.63, 5.2, 4.2, BLUE, 0.2)
	for i in 17:
		var f := 15.1 + i * 1.83
		block(f, f + 1.09, 5.12, 5.8, 4.9, STEEL, 0.17)
	for i in 4:
		var f := 39.1 + i * 2.73
		block(f, f + 1.45, 1.2, 3.38, 8.84, INK, 0.49)
	block(28.9, 37.3, -9.7, -4.1, 7.72, CARBON, 0.47, -0.8)
	block(31.0, 37.5, -24, -8.1, 6.15, GRAPHITE, 0.51, -1.65)
	block(30.6, 37.8, -24.9, -23.3, 6.72, RUBBER, 0.43)
	for i in 2:
		block(32.1 + i * 3.1, 33.2 + i * 3.1, -22.7, -10.2, 6.34, CARBON, 0.19, -1.27)
	for f in [12.7, 25.3, 38.0, 47.5]:
		_stud(f, -1.96, 4.14)
	band(50, 59.5, 0, 1.93, STEEL)
	band(51, 54, 0, 2.78, BLUE)
	band(57, 61.8, 0, 2.3, BLUE)
	band(61.8, 62, 0, 1.58, INK)
	_notch(12, 48.6, 8.2)

func _m1887() -> void:
	panel([Vector2(-22, -13), Vector2(-5, -8), Vector2(15, -2),
			Vector2(12, 2.3), Vector2(-18, 1.0)], 7.2, CHERRY, 0.82)
	block(-24, -21.5, -13.5, 1.3, 7.6, BLUE, 0.48, 3.8)
	block(-21.8, -20.7, -13.0, 1.25, 7.54, BRASS, 0.2, 3.8)
	block(5.2, 9.8, -5.4, 2.4, 7.55, OIL, 0.42, 1.1)
	block(7.9, 10.0, -5.3, 2.54, 7.75, BRASS, 0.27, 1.3)
	panel([Vector2(9, -4.9), Vector2(29, -6.2), Vector2(35, -3.6),
			Vector2(35, 3.8), Vector2(14, 4.7), Vector2(10, 2.5)], 10.1, BRASS, 0.62)
	block(11.5, 32, -3.7, 3.4, 10.3, BLUE, 0.44, 1.5)
	block(13.9, 31.4, -1.4, -0.82, 10.5, COPPER, 0.1, 0.3)
	for f in [17, 22, 27]:
		panel([Vector2(f - 2.2, 0), Vector2(f, -2.35), Vector2(f + 2.2, 0),
				Vector2(f, 2.35)], 10.62, BRASS, 0.12)
		_stud(f, 0, 5.3)
	block(9.8, 13.8, 1.4, 5.84, 2.82, STEEL, 0.34, -2.5)
	for i in 3:
		block(7.4 + i, 7.78 + i, 5.61, 6.16, 2.92, BRASS, 0.08)
	for x in [-2.68, 2.68]:
		var axis := Vector3(x, 1, 0)
		rod(axis + Vector3.FORWARD * 29, axis + Vector3.FORWARD * 73.88, 2.72, 2.63, BLUE, 16)
		for f in [33, 36, 66, 72]:
			rod(axis + Vector3.FORWARD * f, axis + Vector3.FORWARD * (f + 1.0), 2.85, 2.85, BRASS, 16)
		rod(axis + Vector3.FORWARD * 73.7, axis + Vector3.FORWARD * 74, 2.06, 2.06, INK, 16)
	block(32, 73.5, 0, 3.4, 1.86, STEEL, 0.21)
	block(35, 72.6, 3.39, 3.58, 0.63, BRASS)
	loft([Vector4(33, -3.6, 4, 2.5), Vector4(36, -4.3, 5.3, 3.6),
			Vector4(54, -4.15, 5.25, 3.46), Vector4(59, -2.7, 3.8, 2.05)], CHERRY)
	for f in [35, 53]:
		block(f, f + 1.3, -7.8, -0.72, 10.72, BRASS, 0.36)
	_stud(26, -4.7, 4.5)
	_notch(18, 70, SIGHT_LINE[&"m1887"])

func _lever() -> void:
	# Open loop with a warm top edge to read against the dark glove.
	var arc := [Vector2(26, -4.7), Vector2(25.5, -12.5), Vector2(21, -17.0),
			Vector2(7.8, -18.2), Vector2(4, -15.5), Vector2(4, -12),
			Vector2(7.8, -9.3), Vector2(18, -9.65), Vector2(25.8, -8.4)]
	for i in arc.size() - 1:
		var a: Vector2 = arc[i]
		var b: Vector2 = arc[i + 1]
		var overlap := a.direction_to(b) * 0.69
		a -= overlap
		b += overlap
		rod(Vector3(0, a.y, -a.x), Vector3(0, b.y, -b.x), 1.23, 1.23, BRASS, 10)
	block(9, 18, -18.8, -16.3, 3.1, OIL, 0.38)
	_stud(26, -4.7, 3.8)

func _m590() -> void:
	_handle(14, MOSS)
	block(-21.5, 8, -2.6, 2.45, 6.7, SLATE, 0.62)
	block(-22, -18.6, -13.6, 2.81, 7.88, RUBBER, 0.61, 2.85)
	block(-19.4, -18.1, -13, 2.81, 7.96, SIGNAL, 0.22, 2.85)
	panel([Vector2(-19, -12.8), Vector2(9, -5), Vector2(9, -2.1),
			Vector2(-19, -9.4)], 5.5, GRAPHITE, 0.39)
	block(-15, -0.5, 0, 3.55, 7.25, RUBBER, 0.47, 1.9)
	block(5, 36, -5.7, 4.41, 8.6, BLUE, 0.66)
	block(5.2, 34.8, -4.15, 3.51, 8.86, SLATE, 0.35)
	block(16, 31, -1.75, 2.4, 9.0, INK, 0.35, 1.95)
	block(19, 30, -0.97, 1.68, 9.18, STEEL, 0.26, 1.25)
	for i in 3:
		block(7 + 2.47 * i, 8.3 + 2.47 * i, -3.41, 2.9, 9.07, SIGNAL, 0.13, 2.06)
	_stud(32.4, -2.68, 4.5)
	band(34, 83.94, 1, 2.7, BLUE, 16)
	band(82, 83.8, 1, 2.95, SLATE, 16)
	band(83.7, 84, 1, 2.07, INK, 16)
	band(34, 78, -4.5, 2.36, SLATE, 16)
	band(73, 77, -4.5, 2.88, BLUE, 16)
	band(76, 77.2, -4.5, 2.93, SIGNAL, 16)
	band(77, 78.5, -4.5, 2.68, CARBON, 16)
	block(68, 71.4, -6.94, 3.86, 6.23, STEEL, 0.49)
	block(29, 66, 3.26, 4.34, 5.6, GRAPHITE, 0.25)
	for i in 9:
		block(30 + i * 4, 31.72 + i * 4, 2.2, 4.51, 6.41, BLUE, 0.29)
	_notch(12, 79, SIGHT_LINE[&"m590"])
	block(78.3, 79.7, 5.82, 7.51, 0.79, SIGNAL, 0.11)

func _pump() -> void:
	block(41, 60.5, -8.78, -0.81, 9.22, SAND, 0.94)
	block(41.2, 60.4, -9.04, -2.11, 9.51, CARBON, 0.7)
	for i in 7:
		var f := 42.8 + i * 2.4
		block(f, f + 1.48, -9.32, -2.8, 10.25, GRAPHITE, 0.33, 0.86)
	for f in [40.32, 59.4]:
		block(f, f + 1.6, -8.81, -0.46, 9.99, SIGNAL, 0.35)

func _mag7() -> void:
	var tint := BLUE
	var length: float = -TIPS[&"mag7"].z
	_handle(13, tint)
	block(5, 39, -5.5, 4.8, 8.4, STEEL, 0.7)
	block(4.5, 37.5, -4.2, 2.9, 8.6, tint, 0.4)
	band(37, length, 1, 3.1, CARBON)
	band(length - 5, length - 1, 1, 3.44, STEEL)
	band(length - 1, length, 1, 2.5, INK)
	block(34, 55, -5.6, 0.0, 7.9, tint, 0.65)
	for i in 7:
		var f := 35 + 3 * i
		block(f, f + 1.1, -5.8, -0.25, 8.1, RUBBER, 0.33)
	block(26, 34, -16, -4.8, 7.0, GRAPHITE, 0.6)
	block(26, 34, -15, -13, 7.2, THREAD, 0.25)
	for i in 3:
		block(10 + i * 3, 11 + i * 3, 2.5, 5, 8.5, THREAD, 0.1)
	_stud(26, 0, 4.3)
	_notch(15, length - 4, SIGHT_LINE[&"mag7"])

func _rifle() -> void:
	_handle(17, OIL)
	panel([Vector2(-20, -10.9), Vector2(10, -4.0), Vector2(12, 1.37),
			Vector2(-13.4, 1.5), Vector2(-19, 0.3)], 7.74, WALNUT, 1.62)
	block(-21.4, -19.31, -11.2, 0.46, 8.0, BLUE, 0.52, 0.91)
	block(6.71, 9.44, -4.58, 1.57, 7.92, BLUE, 0.49)
	block(2.17, 9.42, 1.26, 1.64, 2.94, STEEL, 0.15)
	rod(Vector3(0, 1.63, -3.9), Vector3(0, 1.78, -3.9), 0.62, 0.56, INK)
	block(7.24, 44.6, -4.91, 1.4, 8.0, BLUE, 0.58)
	block(8.24, 43.7, -3.93, -0.4, 8.19, STEEL, 0.22)
	loft([Vector4(8.1, 0.39, 3.38, 1.9), Vector4(11.6, 1.3, 4.1, 3.4),
			Vector4(34.6, 1.3, 4.1, 3.4), Vector4(38.5, 1.24, 3.56, 2.84)], BLUE)
	for f in [12.6, 31.7, 34.3]:
		band(f, f + 0.67, 1.34, 4.2, STEEL, 20)
	block(7.88, 10.4, 0.16, 2.75, 3.7, STEEL, 0.37)
	block(13.55, 29.92, -1.71, -0.76, 8.43, BLUE, 0.26)
	for f in [10.4, 18.5, 26.4, 36.9, 40.7]:
		_stud(f, -2.65, 4.1)
	# Fan of tapered reliefs follows the sweeping lower silhouette.
	for i in 4:
		var d := 28.6 + i * 2.29
		_curve(d, 2.37, 6.5, BLUE)
		_curve(d + 0.56, 0.69, 6.95, STEEL)
	block(34.6, 44.52, -23.7, -22.09, 7.13, BLUE, 0.3, -0.84)
	band(39.2, 87.85, 1, 1.64, STEEL, 16)
	block(36.5, 44.8, 0.3, 5.71, 6, BLUE, 0.56)
	loft([Vector4(43.3, -1.35, 3.9, 2.72), Vector4(46, -1.54, 4.67, 3.44),
			Vector4(58.5, -1.61, 4.72, 3.43), Vector4(64.5, -1.1, 3.58, 2.74)], WALNUT)
	loft([Vector4(44.6, 2.99, 2.89, 1.9), Vector4(47, 3.01, 3.57, 2.46),
			Vector4(60.7, 3.01, 3.57, 2.46), Vector4(62.53, 2.99, 2.95, 2.08)], WALNUT)
	block(44.5, 63.1, 0.45, 1.29, 7.22, OIL, 0.31)
	for i in 4:
		block(47.3 + i * 3.75, 49.74 + i * 3.75, 0.58, 1.52, 7.33, INK, 0.24)
	block(62.11, 64.66, -3.38, 4.8, 7.41, BLUE, 0.73)
	band(64.15, 72, 3.8, 1.42, BLUE)
	block(69.9, 73.85, 1, 4.52, 3.82, STEEL, 0.27, -1.7)
	band(76.73, 80.3, 1, 2.3, BLUE)
	band(83.8, 87.91, 1, 2.03, BLUE)
	band(87.91, 88, 1, 1.32, INK)
	block(33.3, 43.9, 5.57, 6.7, 4.69, STEEL, 0.26)
	_notch(34.3, 78.7, 8.7)

func _curve(f: float, width: float, depth: float, color: Color) -> void:
	var steps := [Vector2(f, -4), Vector2(f + 0.28, -10.4),
			Vector2(f + 2.36, -16.62), Vector2(f + 6.65, -22.61)]
	for i in 3:
		var a: Vector2 = steps[i]
		var b: Vector2 = steps[i + 1]
		block(b.x, b.x + width, b.y, a.y, depth, color, 0, a.x - b.x)

func _sniper() -> void:
	_handle(16, MOSS)
	block(-23, -19.68, -9.9, 3.46, 8.02, RUBBER, 0.67, 0.87)
	block(-20.77, 13, -2.53, 3.35, 7.8, OLIVE, 0.85)
	block(-17.61, 5.5, 2.54, 4.9, 8.69, GRAPHITE, 0.69)
	block(-20.4, 17.0, -9.61, -6.8, 6.3, MOSS, 0.5, 0.6)
	block(-17.6, -8.6, -7.48, -1.0, 7.1, OLIVE, 0.78)
	panel([Vector2(9, -7.71), Vector2(32, -7.86), Vector2(73.3, -3.34),
			Vector2(74.4, 1.45), Vector2(10, 1.42)], 9.2, OLIVE, 0.9)
	block(16, 64, -3.7, -2.33, 9.3, MOSS, 0.35)
	for f in [13, 21, 32, 41, 53, 65]:
		_stud(f, -2.93, 4.63)
	block(28, 40.5, -14.4, -6.46, 7.0, CARBON, 0.68)
	block(27.77, 40.71, -15.05, -13.45, 7.42, RUBBER, 0.28)
	band(11, 49.1, 1.46, 3.2, STEEL, 20)
	band(46, 108, 1, 1.61, BLUE, 16)
	band(102, 110.84, 1, 2.39, STEEL, 16)
	band(110.84, 111, 1, 1.63, INK)
	block(13, 48, 3.6, 5.45, 5.73, BLUE, 0.43)
	for f in [21, 39]:
		block(f - 1.72, f + 1.72, 4.68, 9.89, 5.3, CARBON, 0.31)
		band(f - 1.66, f + 1.66, 11, 3.76, BLUE, 20)
		_stud(f, 6.3, 2.65)
	# Matte tube and a curved, reflective dark lens under the rubber lip.
	loft([Vector4(6.2, 11, 4.8, 4.8), Vector4(16, 11, 4.7, 4.7),
			Vector4(18.87, 11, 2.85, 2.85), Vector4(41.4, 11, 2.85, 2.85),
			Vector4(48, 11, 5.28, 5.28), Vector4(61, 11, 5.36, 5.36)], CARBON, 28)
	band(5.8, 7.8, 11, 5.11, RUBBER, 28)
	band(5.6, 5.82, 11, 4.72, BLUE, 28)
	band(5.47, 5.61, 11, 4.28, INK, 28)
	loft([Vector4(4.84, 11, 0.24, 0.24), Vector4(4.91, 11, 1.57, 1.57),
			Vector4(5.15, 11, 2.9, 2.9), Vector4(5.49, 11, 3.77, 3.77)], GLASS, 32, true)
	band(12, 15.83, 11, 4.99, BLUE, 28)
	band(59.18, 61.02, 11, 5.54, BLUE, 28)
	band(61, 61.1, 11, 4.72, INK, 28)
	for axis in [Vector3.UP, Vector3.LEFT]:
		var center := Vector3(0, 11, -30)
		rod(center, center + axis * 4.97, 2.75, 2.75, STEEL, 20)
		rod(center + axis * 3.5, center + axis * 5.6, 3.12, 3.12, RUBBER, 20)
		rod(center + axis * 5.4, center + axis * 5.96, 2.81, 2.69, BLUE, 20)

func _handle(f: float, color: Color) -> void:
	block(f - 5.46, f + 2.31, -18.87, -3.65, 6.31, CARBON, 0.79, 3.78)
	block(f - 4.9, f + 1.74, -17.4, -6.1, 6.74, color, 0.79, 2.77)
	block(f - 5.96, f + 2.66, -19.8, -18.0, 6.88, RUBBER, 0.46)
	for i in 7:
		block(f - 3.85 + i * 0.33, f + 1.13 + i * 0.33,
				-16.1 + i * 1.38, -15.76 + i * 1.38, 6.85, RUBBER, 0.11)
	block(f + 6.21, f + 7.41, -8.84, -4.31, 1.7, CARBON, 0.19, 1.61)
	block(f + 3.05, f + 11.2, -10.16, -9.16, 2.35, BLUE, 0.19)
	block(f + 10.64, f + 11.62, -9.9, -3.69, 2.4, BLUE, 0.21, 1.23)

func _stud(f: float, height: float, half_width: float) -> void:
	var center := Vector3(0, height, -f)
	var span := Vector3.RIGHT * (half_width + 0.12)
	rod(center - span, center + span, 0.65, 0.65, INK)
	span.x += 0.11
	rod(center - span, center + span, 0.45, 0.45, STEEL, 8)

func _notch(back: float, front: float, y: float) -> void:
	block(back - 1.6, back + 1.8, y - 2.48, y - 1.18, 5.55, BLUE, 0.2)
	for side in [-1, 1]:
		block(back - 1.55, back + 1.63, y - 1.39, y + 0.29, 1.68, BLUE, 0.22, 0.0, side * 1.88)
	block(front - 1.25, front + 1.1, 1.14, y - 1.85, 2.24, BLUE, 0.16)
	block(front - 0.54, front + 0.54, y - 1.94, y - 0.13, 0.69, STEEL, 0.07)

static func burst() -> MeshInstance3D:
	if not _burst:
		var painter := new()
		painter.rod(Vector3.BACK * 1.5, Vector3.FORWARD * 8, 3.9, 0.3, Color("fffaadff"), 7)
		for i in 7:
			var axis := Vector3.RIGHT.rotated(Vector3.BACK, i * TAU / 7.0)
			var end := axis * (5.5 + 3.5 * sin(i * 4.2)) + Vector3.FORWARD * (8.0 + i * 0.7)
			painter.rod(Vector3.ZERO, end, 2.7, 0.03, Color("ff821dff"), 4)
			painter.rod(Vector3.BACK * 2, end * 0.7, 2.4, 0.03, Color("fff7caff"), 4)
		_burst = painter.bake()
	var result := MeshInstance3D.new()
	result.mesh = _burst
	result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return result
