extends MultiMeshInstance3D

const AMBER := Color("ffab36")
const EMBER := Color("ff5925")
const FROST := Color("44efff")
const LIME := Color("c4fc48")
const LIGHT := Color("fff9d2")

class Shard:
	var origin: Vector3
	var velocity: Vector3
	var gravity: float
	var axes: Basis
	var age: float
	var duration: float
	var color: Color

var _pool: Array[Shard] = []
var _count := 0
var low_quality := false


func _ready() -> void:
	multimesh.instance_count = 256
	for i in multimesh.instance_count:
		_pool.append(Shard.new())
	clear()


func clear() -> void:
	_count = 0
	multimesh.visible_instance_count = 0
	set_process(false)


func _process(delta: float) -> void:
	# Keep the active prefix packed, so all feedback shares one draw call.
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_position if camera else Vector3.INF
	var i := 0
	while i < _count:
		var bit := _pool[i]
		if bit.age >= bit.duration:
			_count -= 1
			_pool[i] = _pool[_count]
			_pool[_count] = bit
			continue
		var fraction := bit.age / bit.duration
		var size := 1.0 - fraction * fraction
		var pos := bit.origin + bit.velocity * bit.age
		pos.y -= 0.5 * bit.gravity * bit.age * bit.age
		# Fade near-eye particles rather than filling the first-person view.
		size *= smoothstep(0.32, 0.85, pos.distance_to(eye))
		multimesh.set_instance_transform(i, Transform3D(bit.axes * size, pos))
		multimesh.set_instance_color(i, bit.color)
		bit.age += delta
		i += 1
	multimesh.visible_instance_count = _count
	if _count == 0:
		set_process(false)


func _spawn(pos: Vector3, speed: Vector3, axes: Basis, tint: Color, seconds: float, gravity := 0.0) -> void:
	if _count == _pool.size():
		return
	if _count == 0:
		set_process(true)
	var bit := _pool[_count]
	bit.origin = pos
	bit.velocity = speed
	bit.gravity = gravity
	bit.axes = axes
	bit.color = tint
	bit.age = 0.0
	bit.duration = seconds
	_count += 1


func _spray(pos: Vector3, amount: int, tint: Color, speed: float, size: float, seconds: float) -> void:
	for i in (ceili(amount * 0.5) if low_quality else amount):
		var dir := Vector3(randf_range(-1, 1), randf_range(-0.3, 1), randf_range(-1, 1)).normalized()
		var axes := Basis(Quaternion(Vector3.UP, dir)).scaled_local(Vector3(size, size * 3.6, size))
		var color := LIGHT if i % 4 == 0 else tint
		_spawn(pos, dir * randf_range(0.38, 1.0) * speed, axes, color, randf_range(0.5, 1.0) * seconds, 9.0)


func _ring(pos: Vector3, tint: Color, radius: float, seconds: float) -> void:
	var count := 10 if low_quality else 18
	for i in count:
		var axes := Basis(Vector3.UP, TAU * i / count)
		var size := Vector3(radius * 2.5 / count, 0.03, 0.038)
		_spawn(pos + axes.z * 0.12, axes.z * radius / seconds, axes.scaled_local(size), tint, seconds)


func _rise(pos: Vector3, tint: Color, width: float, height: float) -> void:
	for i in (10 if low_quality else 22):
		var offset := Vector3(randf_range(-width, width), 0, randf_range(-width, width))
		var speed := Vector3.UP * height * randf_range(1.1, 2.9)
		var size := Vector3(0.05, randf_range(0.09, 0.32), 0.05)
		_spawn(pos + offset, speed, Basis.from_scale(size), LIGHT if i % 3 == 0 else tint, randf_range(0.32, 0.62))


func _blast(pos: Vector3) -> void:
	var count := 6 if low_quality else 12
	for i in count:
		var axes := Basis(Vector3.UP, TAU * i / count).rotated(Vector3.RIGHT, randf_range(-0.6, 0.6))
		var speed := axes.z * randf_range(0.8, 1.7) + Vector3.UP * 2.4
		var smoke := i % 3 == 0
		var tint := Color("525064") if smoke else AMBER
		_spawn(pos, speed, axes * randf_range(0.38, 0.56), tint, 0.54 if smoke else 0.31)
	_spray(pos, 27, EMBER, 7.8, 0.096, 0.63)
	_spray(pos, 16, AMBER, 4.4, 0.22, 0.32)
	_ring(pos + Vector3.UP * 0.09, LIGHT, 3.0, 0.34)


func _revive(pos: Vector3) -> void:
	_rise(pos + Vector3.DOWN * 1.1, LIME, 0.38, 1.6)
	_ring(pos + Vector3.DOWN, LIME, 0.82, 0.4)
	var camera := get_viewport().get_camera_3d()
	var axes := camera.global_basis if camera else Basis.IDENTITY
	for i: int in [-1, 1]:
		var start := pos + axes.x * (0.55 * i) + Vector3.DOWN * (0.35 + i * 0.18)
		for size in [Vector3(0.22, 0.065, 0.035), Vector3(0.065, 0.22, 0.035)]:
			_spawn(start, Vector3.UP * 1.9, axes.scaled_local(size), LIME, 0.58)


func tracer(origin: Vector3, end: Vector3, impact: bool) -> void:
	var distance := origin.distance_to(end)
	if distance < 0.1:
		return
	var dir := origin.direction_to(end)
	var right := dir.cross(Vector3.UP).normalized()
	var start := origin + dir * 0.65 + right * 0.16 + dir.cross(right) * 0.15
	if distance > 1.4:
		var length := minf(4.0, distance * 0.4)
		var line := start.direction_to(end)
		var axes := Basis(Quaternion(Vector3.BACK, line)).scaled_local(Vector3(0.014, 0.014, length))
		start += line * length * 0.5
		_spawn(start, (end - start - line * length * 0.5) / 0.062, axes, LIGHT, 0.062)
	if impact:
		_spray(end - dir * 0.03, 5, AMBER, 2.7, 0.019, 0.21)


func burst(kind: String, pos: Vector3) -> void:
	match kind:
		"hit":
			_spray(pos, 7, AMBER, 2.4, 0.026, 0.2)
		"head":
			_spray(pos, 13, LIME, 3.6, 0.035, 0.28)
		"kill":
			_rise(pos + Vector3.DOWN * 0.4, EMBER, 0.36, 1.3)
			_ring(pos, AMBER, 1.0, 0.26)
		"knock":
			_spray(pos, 12, EMBER, 2.0, 0.046, 0.47)
		"revive":
			_revive(pos)
		"wall":
			_rise(pos, FROST, 1.25, 2.1)
			_ring(pos + Vector3.UP * 0.06, FROST, 1.88, 0.34)
		"explosion":
			_blast(pos)
		"grenade", "reload":
			_spray(pos + Vector3.DOWN * 0.46, 3, FROST, 0.8, 0.01, 0.14)
		"jump":
			_spray(pos + Vector3.UP * 0.04, 5, Color("c2b295"), 1.72, 0.027, 0.26)
