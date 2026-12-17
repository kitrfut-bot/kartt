shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D ripples : repeat_enable, filter_linear_mipmap;
uniform vec3 lagoon : source_color = vec3(0.02, 0.85, 0.77);
uniform vec3 deep : source_color = vec3(0.02, 0.51, 0.7);
uniform vec3 far_water : source_color = vec3(0.19, 0.68, 0.74);
uniform vec3 foam : source_color = vec3(0.88, 1.0, 0.91);
varying vec2 surface;

void vertex() {
	surface = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	// Two counter-moving ripple fields only catch sunlight at their intersections.
	vec2 uv = surface * vec2(0.015, 0.044);
	vec2 t = TIME * vec2(0.0018, 0.0012);
	float a = texture(ripples, uv + t, -1.3).r;
	float b = texture(ripples, uv * 1.4 - t, -1.4).r;
	float n = (a + b) * 0.5;
	float depth = smoothstep(0.0, 26.0, -surface.y);
	float glint = 1.0 - smoothstep(0.0, 0.75, abs(surface.x / (4.3 - surface.y) + 0.21));
	vec3 water = mix(lagoon, deep, depth * 0.79 + (1.0 - glint) * 0.22);
	water = mix(water, far_water, smoothstep(26.0, 70.0, -surface.y));
	water = mix(water, deep, smoothstep(0.67, 0.72, a) * 0.37);
	water = mix(water, foam, smoothstep(0.60, 0.63, n) * 0.13);
	ALBEDO = mix(water, foam, smoothstep(0.84 - glint * 0.13, 0.92 - glint * 0.11, n));
}
