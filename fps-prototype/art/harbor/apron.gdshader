shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D markings : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D aggregate : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool relief = true;

void fragment() {
	ALBEDO = texture(markings, UV).rgb * 0.89;
	if (relief) {
		vec3 grain = texture(aggregate, UV * 19.0).rgb;
		ALBEDO *= 1.0 + (grain.r - 0.5) * 0.64;
		NORMAL_MAP = grain;
		NORMAL_MAP_DEPTH = 0.5;
	}
	ROUGHNESS = 0.92;
}
