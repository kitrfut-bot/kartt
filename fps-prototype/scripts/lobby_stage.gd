extends TextureRect

# The model's vertex colours contain the baked lighting, including the visor reflection.
const FINISH := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform bool scarf;
void vertex() {
	if (scarf) {
		VERTEX.y += 0.024 * VERTEX.x * sin(TIME * 3.5 - VERTEX.x * 2.4);
	}
}
void fragment() {
	ALBEDO = COLOR.rgb;
}
"""

@onready var _portrait: SubViewport = $Portrait
@onready var _actor: Node3D = $Portrait/Operator
@onready var _head: Node3D = $Portrait/Operator/Head
@onready var _scarf: MeshInstance3D = $Portrait/Operator/Ribbon
@onready var _left: Node3D = $Portrait/Operator/Left
@onready var _right: Node3D = $Portrait/Operator/Right

var _time := 0.0

func _ready() -> void:
	if "--server" in OS.get_cmdline_user_args() or OS.has_feature("dedicated_server"):
		set_process(false)
		return
	texture = _portrait.get_texture()
	var finish := ShaderMaterial.new()
	finish.shader = Shader.new()
	finish.shader.code = FINISH
	for part: MeshInstance3D in _actor.get_children():
		part.material_override = finish
	_scarf.material_override = finish.duplicate()
	_scarf.material_override.set_shader_parameter(&"scarf", true)
	Settings.quality_changed.connect(_quality)
	_quality()

func _quality() -> void:
	_portrait.size = Vector2i(Vector2(960, 720) * Settings.SCALES[Settings.quality])
	_portrait.msaa_3d = Viewport.MSAA_2X if Settings.quality >= 2 else Viewport.MSAA_DISABLED

func _process(delta: float) -> void:
	_time += delta
	var breath := sin(_time * 1.65)
	_actor.position.y = 0.033 * breath
	_actor.rotation.y = sin(_time * 0.71) * 0.043
	_head.rotation.y = sin(_time * 0.85) * 0.15 + sin(_time * 1.51) * 0.04
	_head.rotation.x = sin(_time * 1.47) * 0.039
	_head.rotation.z = cos(_time * 0.72) * 0.037
	_left.rotation.z = breath * -0.012
	_right.rotation.z = breath * 0.018
	_scarf.rotation.z = sin(_time * 2.5) * 0.042 + sin(_time * 4.8) * 0.024
	queue_redraw()

func _draw() -> void:
	for i in 26:
		var t := fposmod(_time * (0.07 + 0.016 * (i % 4)) + i * 0.618, 1.0)
		var pos := Vector2(size.x * fposmod(i * 0.417, 1.0) + 110 * t, size.y * (1.08 - 0.57 * t))
		var tint := Color(1.0, 0.67, 0.26, 0.82 * sin(PI * t))
		draw_line(pos, pos + Vector2(0.8, -1.2) * (1 + i % 3), tint, 1.8, true)
