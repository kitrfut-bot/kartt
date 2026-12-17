shader_type spatial;
render_mode unshaded;

uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform vec3 shallow : source_color = vec3(0.33, 0.46, 0.41);
uniform vec3 deep : source_color = vec3(0.26, 0.36, 0.39);

void fragment() {
	vec2 p = UV * vec2(11.0, 15.0);
	vec3 tide = texture(ripples, p + vec2(0.0, TIME * 0.027)).rgb;
	float chop = texture(ripples, p * 1.74 - vec2(TIME * 0.011, TIME * 0.025)).g;
	float wave = tide.r * 0.55 + chop * 0.45;
	float glint = smoothstep(0.61, 0.8, wave);
	float depth = dot(NORMAL, VIEW) * 1.45 + tide.b * 0.6 + wave * 0.5 - 0.47;
	ALBEDO = mix(deep, shallow, clamp(depth, 0.0, 1.0));
	ALBEDO += vec3(0.9, 0.8, 0.63) * glint * 0.71;
}
