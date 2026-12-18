extends "res://scripts/viewmodel_mesh.gd"
## The moving glove is a separate rigid batch. Hands and sleeve cuffs are shared
## across the selection; only their attachment points change.

static var _hands: Dictionary[StringName, ArrayMesh] = {}

var _short_cuff := false

static func glove(kind: StringName, short_cuff := false) -> MeshInstance3D:
	var key := StringName(str(kind) + "_cuff") if short_cuff else kind
	if not _hands.has(key):
		var painter := new()
		painter._short_cuff = short_cuff
		if kind == &"right":
			painter._right()
		else:
			painter._left(kind == &"compact")
		_hands[key] = painter.bake()
	var result := MeshInstance3D.new()
	result.mesh = _hands[key]
	result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return result

func _sleeve(wrist: Vector3, elbow: Vector3) -> void:
	var axis := (elbow - wrist).normalized()
	if _short_cuff:
		rod(wrist - axis * 2.45, wrist + axis * 4.0, 5.25, 6.38, LEATHER, 16)
		return
	var top := Vector3.UP.slide(axis).normalized()
	var side := axis.cross(top)
	rod(wrist - axis * 2.45, wrist + axis * 10.7, 5.25, 6.38, HIDE, 16)
	rod(wrist + axis * 3.4, wrist + axis * 7.86, 5.86, 6.38, LEATHER, 16)
	rod(wrist + axis * 3.9, wrist + axis * 7.4, 6.1, 6.49, HIDE, 16)
	for i in 9:
		var angle := (i - 4) * 0.18
		var up := top.rotated(axis, angle)
		var across := side.rotated(axis, angle) * 0.34
		var p := wrist + axis * 6.76 + up * 6.4
		rod(p - across, p + across, 0.074, 0.074, THREAD, 5)

	# Off-axis folds break up the silhouette at the bunched cotton cuff.
	var last := PackedVector3Array()
	var seam := PackedVector3Array()
	var folds := [Vector2(7.9, 5.8), Vector2(8.36, 7.17), Vector2(9.21, 7.41),
			Vector2(12.42, 7.68), Vector2(13.09, 7.13), Vector2(14.62, 8.81),
			Vector2(17.42, 9.05), Vector2(19.83, 8.47), Vector2(20.59, 9.32),
			Vector2(22.4, 9.57), Vector2(25.22, 8.54), Vector2(27.89, 10.25),
			Vector2(31.64, 10.5), Vector2(33.21, 9.8), Vector2(38, 10.1),
			Vector2(maxf(42.0, wrist.distance_to(elbow)), 10.5)]
	for i in folds.size():
		var ring := PackedVector3Array()
		var crumple := 0.18 if i < 5 else 1.0
		for j in 20:
			var a := TAU * j / 20
			var bulge := 0.5 * sin(3 * a + i * 0.4) + 0.29 * cos(a * 5 + i)
			var radius: float = folds[i].y + bulge * crumple
			var along: float = folds[i].x + (1.8 * sin(a + 0.53 * i) + bulge) * crumple
			ring.append(wrist + axis * along + (top * cos(a) * 0.95 + side * sin(a)) * radius)
		if i > 0:
			_round_bridge(last, ring, TWILL if i < 5 else CANVAS, i > 2 and i != 5)
		if i >= 4:
			seam.append(ring[2] + top * 0.055)
		last = ring
	for i in range(1, seam.size()):
		var a := seam[i - 1]
		var b := seam[i]
		rod(a, b, 0.132, 0.132, TWILL, 6)
		for stitch in 3:
			var from := a.lerp(b, stitch / 3.0) + top * 0.14
			rod(from, from + (b - a) * 0.2, 0.047, 0.047, THREAD, 4)

func _right() -> void:
	_sleeve(Vector3(5, -11, -7), Vector3(20, -26, 16))
	rod(Vector3(6, -11.5, -4.5), Vector3(5, -11, -9), 4.56, 5.65, LEATHER, 16, 1.16)
	rod(Vector3(5, -11, -9), Vector3(4, -11, -17), 5.65, 5.0, LEATHER, 16, 1.16)
	for i in 4:
		var y := -7.1 - i * 2.72
		var f := 19.6 - i * 0.84
		rod(Vector3(5, y, -f + 1.4), Vector3(-2.35, y - 0.5, -f), 1.76, 1.59, HIDE, 10)
		rod(Vector3(-2.35, y - 0.5, -f), Vector3(-3.47, y - 0.96, -f + 4.5), 1.56, 1.34, LEATHER, 10)
	rod(Vector3(4.1, -9.5, -7.4), Vector3(-2.25, -6.3, -11.62), 3.48, 1.98, HIDE)
	rod(Vector3(0, -7.3, -9.9), Vector3(-1.93, -6.47, -11.56), 2.42, 2.21, LEATHER)
	rod(Vector3(-1.4, -6.8, -10.7), Vector3(-3.1, -6.65, -15.6), 2.16, 1.68, LEATHER)

func _left(compact: bool) -> void:
	_sleeve(Vector3(-9, -11.8, -44), Vector3(-53, -24, -6))
	rod(Vector3(-11.6, -12.36, -41.8), Vector3(-1.0, -10.3, -49), 4.49, 5.31, LEATHER)
	rod(Vector3(-8.6, -10.6, -42), Vector3(-6.2, -6.4, -47.4), 4.68, 3.52, HIDE)
	var thumb := Vector3(-5.27, -4.27 if compact else -2.6, -49.9)
	rod(Vector3(-6.4, -7.1, -45.75), thumb, 3.1, 2.45, SUEDE)
	rod(thumb + Vector3.BACK, thumb + Vector3(0.85, 0.86, -3.8), 2.41, 1.99, LEATHER)
	rod(thumb + Vector3(0.79, 0.84, -3.58), thumb + Vector3(1.15, 0.88, -4.73), 2, 1.28, LEATHER)
	for i in 4:
		var f := 44.0 + i * 3.2
		var y := -11.2 + i * 0.32
		rod(Vector3(-2.2, y + 0.48, -f), Vector3(4.1, y, -f), 1.92, 1.67, HIDE, 10)
		rod(Vector3(3.86, y - 0.73, -f), Vector3(5.17, y + 5.2, -f), 1.66, 1.61, SUEDE, 10)
		rod(Vector3(5.14, y + 4.61, -f), Vector3(4.52, y + 7.68, -f - 0.51), 1.71, 1.48, LEATHER, 10)
