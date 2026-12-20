extends Node3D
## Shared skinned kit plus two rigid batches for an articulated prop.

const Art := preload("res://scripts/viewmodel_art.gd")
const PROP_SCALE := 0.71
const PROP_ORIGIN := Vector3(0, 0.018, 0.111)
const KIT := preload("res://art/squads/field_kit.glb")
const DRILL := preload("res://art/squads/drill.webp")
const PORTRAIT := preload("res://art/squads/portrait.webp")
const CLOTH := [Color("7d876b"), Color("ab8962")]
const TAPE := [Color("396995"), Color("a1382c")]
const SKIN := [Color("fffaef"), Color("bc8e73"), Color("e9bd9b"), Color("906550")]
const PROPS := {&"rifle": &"Rifle", &"pistol": &"Pistol", &"smg": &"Smg", &"sniper": &"Sniper"}
const FABRIC := """
shader_type spatial;
uniform sampler2D portrait : source_color, filter_linear_mipmap;
uniform sampler2D drill : filter_linear_mipmap, repeat_enable;
uniform vec3 cloth : source_color;
uniform vec3 tape : source_color;
uniform vec3 skin : source_color;
uniform mat4 neck_fit;

// In the skin swatch only the neck uses negative V. The identity transform keeps the stock rig.
bool fitted_neck(float swatch, float v) {
	return neck_fit[3].y > 0.0 && swatch > 2.5 && swatch < 3.5 && v < 0.0;
}

void vertex() {
	if (fitted_neck(UV2.x, UV.y) && UV.y < -0.80) {
		// The three upper loops run from inside the collar to inside the skull.
		float mid = step(1.0, -UV.y);
		float top = step(1.09, -UV.y);
		float angle = TAU * UV.x;
		vec2 radius = vec2(0.074, 0.081) - mid * vec2(0.023, 0.034) - top * vec2(0.005, 0.009);
		vec3 ring = vec3(-sin(angle) * radius.x, 0.50 * (mid + top), cos(angle) * radius.y);
		VERTEX = (neck_fit * vec4(ring, 1.0)).xyz;
	} else if (neck_fit[3].y > 0.0 && UV2.x < 0.5 && UV.y < -0.77) {
		// The back of the scarf sits forward of the original neck.
		float rear = max(cos(TAU * UV.x), 0.0);
		VERTEX += neck_fit[2].xyz * (0.066 * rear);
	}
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	}
}

// UV2.x selects a swatch. Drill packs camouflage, woven cotton and leather grain.
void fragment() {
	vec3 grain = texture(drill, UV).rgb;
	vec3 base = COLOR.rgb;
	ROUGHNESS = 0.92;
	if (UV2.x < 0.5) {
		base *= grain.g * 1.3;
	} else if (UV2.x < 1.5) {
		base *= cloth * grain.r * 1.4;
	} else if (UV2.x < 2.5) {
		base *= tape * grain.g * 1.3;
	} else if (UV2.x < 3.5) {
		base *= skin * grain.b * 1.3;
		if (fitted_neck(UV2.x, UV.y)) {
			float front = max(-cos(TAU * UV.x), 0.0);
			float shadow = smoothstep(0.99, 1.08, -UV.y + 0.038 * front * front);
			vec3 tone = mix(vec3(1.0, 0.75, 0.57), vec3(0.64, 0.28, 0.17), shadow);
			if (!OUTPUT_IS_SRGB) {
				tone = pow(tone, vec3(2.2));
			}
			base = tone * 0.16;
			EMISSION = tone * 0.84;
		}
		ROUGHNESS = 0.78;
	} else if (UV2.x < 4.5) {
		base *= grain.b * 1.3;
		ROUGHNESS = 0.62;
	} else {
		base = skin * texture(portrait, UV).rgb;
		ROUGHNESS = 0.75;
	}
	ALBEDO = base;
}
"""

static var _shader: Shader
static var _world_finish: StandardMaterial3D
var _shotgun: MeshInstance3D
var _kind: StringName
var _evo_level := 0
var rig: Skeleton3D
var hat: int
var prop: int

func _init(team: int, weapon: StringName, slot: int) -> void:
	var kit := KIT.instantiate()
	add_child(kit)
	rig = kit.get_node("FieldOperator/Skeleton3D")
	var uniform_mesh: MeshInstance3D = rig.get_node("Uniform")
	uniform_mesh.custom_aabb = AABB(Vector3(-0.92, -0.1, -1.35), Vector3(1.84, 2.4, 2.15))
	if not _shader:
		_shader = Shader.new()
		_shader.code = FABRIC
	var material := ShaderMaterial.new()
	material.shader = _shader
	material.set_shader_parameter(&"cloth", CLOTH[team])
	material.set_shader_parameter(&"tape", TAPE[team])
	material.set_shader_parameter(&"skin", SKIN[slot % SKIN.size()])
	material.set_shader_parameter(&"portrait", PORTRAIT)
	material.set_shader_parameter(&"drill", DRILL)
	uniform_mesh.material_override = material

	hat = rig.find_bone(&"Helmet" if team == 0 else &"Cap")
	select_prop(weapon)

func select_prop(weapon: StringName, level := 0) -> void:
	_kind = weapon
	_evo_level = level
	if _shotgun:
		_shotgun.hide()
		_shotgun.queue_free()
		_shotgun = null
	if Art.has_action(weapon) or level > 0:
		_shotgun = Art.body(weapon)
		if level > 0:
			Settings.Evo.apply(_shotgun, weapon, level)
		else:
			# World props must respect cover.
			if not _world_finish:
				_world_finish = StandardMaterial3D.new()
				_world_finish.vertex_color_use_as_albedo = true
				_world_finish.vertex_color_is_srgb = true
				_world_finish.roughness = 0.52
				_world_finish.metallic = 0.16
			_shotgun.material_override = _world_finish
			_shotgun.get_node("Action").material_override = _world_finish
		add_child(_shotgun)
		_shotgun.hide()
	prop = rig.find_bone(PROPS.get(weapon, &"Rifle"))
	# Collapse unused accessories inside the torso without creating extra draw calls.
	for part in [&"Cap", &"Helmet"] + PROPS.values():
		var bone := rig.find_bone(part)
		if bone != hat and (bone != prop or _shotgun != null):
			rig.set_bone_pose_position(bone, Vector3(0, 1.2, 0))
			rig.set_bone_pose_scale(bone, Vector3.ONE * 0.001)
