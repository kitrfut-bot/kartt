extends Node3D
## Presentation only. Dedicated servers never create this branch.

const Art := preload("res://scripts/grenade_art.gd")
const Audio := preload("res://scripts/grenade_audio.gd")
const Blast := preload("res://scripts/grenade_blast.gd")
const Gloves := preload("res://scripts/viewmodel_gloves.gd")
const Operator := preload("res://scripts/squad_operator.gd")
const DOTS := 80

class Indicator extends Control:
	const ICON := preload("res://art/icons/grenade.svg")
	const DANGER := Color("ff4937")
	const DARK := Color("171912eb")
	var left := 0.0
	var fraction := 0.0
	var danger := Vector2.ZERO
	var countdown := 0.0

	func _draw() -> void:
		var center := size * 0.5
		if left > 0.0:
			var pos := center + Vector2(-51, 58)
			var color := GameUI.GOLD if left > 1.0 else DANGER
			draw_rect(Rect2(pos, Vector2(102, 41)), DARK)
			draw_texture_rect(ICON, Rect2(pos + Vector2(9, 5), Vector2.ONE * 27), false, color)
			draw_string(GameUI.BOLD, pos + Vector2(39, 27), "%.1f s" % left, HORIZONTAL_ALIGNMENT_CENTER, 55, 23)
			draw_rect(Rect2(pos + Vector2(0, 37), Vector2(102 * fraction, 4)), color)
		if danger != Vector2.ZERO:
			var pos := center + danger * 137.0
			var pulse := 0.5 + 0.5 * sin(countdown * 17.0)
			var tip := pos + danger * (35.0 + 5.0 * pulse)
			var wing := danger.orthogonal() * 10.0
			draw_colored_polygon([tip, tip - danger * 12.0 - wing, tip - danger * 12.0 + wing], DANGER)
			draw_circle(pos, 24.0, DARK, true, -1.0, true)
			draw_arc(pos, 21.0, 0, TAU, 32, DANGER, 3.0 + pulse * 2.0, true)
			draw_texture_rect(ICON, Rect2(pos - Vector2.ONE * 14, Vector2.ONE * 28), false)
			var label := pos + Vector2(-22.0, -47.0 if danger.y > 0.45 else 24.0)
			draw_rect(Rect2(label, Vector2(44, 23)), DARK)
			draw_string(GameUI.BOLD, label + Vector2(0, 18), "%.1f" % countdown, HORIZONTAL_ALIGNMENT_CENTER, 44, 20)

var _player: Player
var _operator: Operator
var _audio := Audio.new()
var _ui := Indicator.new()
var _preview := MultiMeshInstance3D.new()
var _held := Node3D.new()
var _shell := Art.shell(true)
var _right := Gloves.glove(&"right")
var _left := Gloves.glove(&"compact")
var _pull := Art.pull()
var _effects := Node3D.new()
var _age := 0.0
var _follow := 0.0
var _resume_weapon := false

func setup(player: Player) -> void:
	_player = player
	add_child(_audio)
	add_child(_effects)
	var layer := CanvasLayer.new()
	layer.layer = 11
	add_child(layer)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_ui)
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bead := SphereMesh.new()
	bead.radial_segments = 6
	bead.rings = 3
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	bead.material = material
	_preview.multimesh = MultiMesh.new()
	_preview.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_preview.multimesh.use_colors = true
	_preview.multimesh.mesh = bead
	_preview.multimesh.instance_count = DOTS
	_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_preview.hide()
	add_child(_preview)
	add_child(_held)
	_held.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_held.add_child(_shell)
	_held.add_child(_right)
	_held.add_child(_left)
	_held.add_child(_pull)
	_right.position = Vector3(-0.007, 0.033, 0.145)
	_held.hide()
	set_process(false)

func reset() -> void:
	finish(false)
	clear_warning()
	for root in [_effects, _audio]:
		for child in root.get_children():
			child.queue_free()

func begin() -> void:
	_age = 0.0
	_follow = 0.0
	_audio.pin()
	_resume_weapon = _player.weapons.is_processing()
	_player.weapons.ads_amount = 0.0
	_player.weapons.set_process(false)
	if not _operator:
		for child in _player.get_children():
			if child is Operator:
				_operator = child
				break
	_held.show()
	_shell.show()
	set_process(true)

func hold(remaining: float, total: float) -> void:
	_age = total - remaining
	_ui.left = remaining
	_ui.fraction = remaining / total
	_ui.queue_redraw()

func finish(toss: bool) -> void:
	_preview.hide()
	_ui.left = 0.0
	_ui.queue_redraw()
	if _resume_weapon:
		_player.weapons.set_process(true)
		_resume_weapon = false
	_follow = 0.24 if toss and not _player.third_person else 0.0
	_shell.hide()
	_held.visible = _follow > 0.0
	set_process(_held.visible)

func _process(delta: float) -> void:
	var fp := not _player.third_person
	if not fp and _follow > 0.0:
		finish(false)
		return
	_right.visible = fp
	_left.visible = fp and _age < 0.39 and _follow == 0.0
	_pull.visible = _age < 0.39 and _follow == 0.0
	var tug := smoothstep(0.09, 0.38, _age)
	var pull := Vector3(-0.44, -0.17, 0.04) * tug
	_pull.position = Vector3(0, 0.065, 0.016) + pull
	_shell.material_override = null if fp else Art._world
	_pull.material_override = _shell.material_override
	_held.visible = fp or is_instance_valid(_operator)
	if not fp:
		if _operator:
			var rig := _operator.rig
			var hand := rig.get_bone_global_pose(rig.find_bone(&"HandL"))
			_held.global_transform = rig.global_transform * hand.translated_local(Vector3(0.0, 0.065, -0.035))
		return
	_player.weapons.hide()
	_left.position = Vector3(-0.105, 0.115, 0.52) + pull
	var pos := Vector3(0.138, -0.111, -0.295)
	pos.y += sin(_age * 4.2) * 0.003 - (1.0 - smoothstep(0.0, 0.11, _age)) * 0.08
	var turn := Vector3(0.08, -0.32, -0.23 + 0.18 * tug)
	if _follow > 0.0:
		_follow = maxf(0.0, _follow - delta)
		var t := 1.0 - _follow / 0.24
		pos += Vector3(-0.08 * t, 0.09 * sin(PI * t) - 0.25 * t * t, -0.18 * t)
		turn.x -= t
		if _follow <= 0.0:
			_held.hide()
			set_process(false)
	_held.global_transform = _player.camera.global_transform * Transform3D(Basis.from_euler(turn), pos)

func dot(index: int, point: Vector3, distance: float, bounce_hit: bool, last: bool) -> void:
	var width := minf(0.19, distance * 0.014)
	if bounce_hit or last:
		width *= 2.4
	var pose := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * width), _preview.to_local(point))
	_preview.multimesh.set_instance_transform(index, pose)
	_preview.multimesh.set_instance_color(index, Indicator.DANGER if last else GameUI.GOLD)

func show_arc(count: int) -> void:
	_preview.multimesh.visible_instance_count = count
	_preview.show()

func warn(point: Vector3, remaining: float) -> void:
	var offset := point - _player.global_position
	var local := offset.rotated(Vector3.UP, -_player.camera_rig.global_rotation.y)
	_ui.danger = Vector2(local.x, local.z).normalized()
	if _ui.danger == Vector2.ZERO:
		_ui.danger = Vector2.DOWN
	_ui.countdown = remaining
	_ui.queue_redraw()

func clear_warning() -> void:
	_ui.danger = Vector2.ZERO
	_ui.queue_redraw()

func projectile(origin: Vector3) -> MeshInstance3D:
	var model := Art.shell()
	_effects.add_child(model)
	model.scale *= 1.55
	model.global_position = origin
	model.reset_physics_interpolation()
	return model

func bounce(point: Vector3) -> void:
	_audio.bounce(point.distance_to(_player.camera.global_position))

func explode(point: Vector3) -> void:
	var blast := Blast.new()
	_effects.add_child(blast)
	blast.setup(point)
	var distance := point.distance_to(_player.camera.global_position)
	_player.add_trauma(1.0 - smoothstep(1.0, 17.0, distance))
	_audio.explode(distance)
