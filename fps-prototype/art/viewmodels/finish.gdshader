shader_type spatial;
render_mode unshaded, fog_disabled;

// Packed, tiling surface studies: scuffed steel, walnut grain, cotton twill.
uniform sampler2D surfaces : filter_linear_mipmap, repeat_enable;
uniform int quality = 2;
varying vec3 local;

void vertex() {
	local = VERTEX;
	// Keep the foreground in front of walls without losing its own depth ordering.
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (PROJECTION_MATRIX[3][3] == 0.0) {
		POSITION.z = mix(POSITION.z, POSITION.w, 0.80);
	}
}

void fragment() {
	float kind = COLOR.a;
	float wood = step(0.34, kind) - step(0.43, kind);
	float fabric = 1.0 - step(0.06, kind);
	float metal = smoothstep(0.51, 0.63, kind);
	float lens = step(0.82, kind);
	vec3 n = normalize(NORMAL);
	vec3 r = reflect(-VIEW, n);
	float sky = 0.5 + 0.5 * n.y;
	float key = max(0.0, dot(n, vec3(-0.56, 0.79, 0.24)));
	vec3 fill = mix(vec3(0.34, 0.30, 0.26), vec3(0.86, 0.91, 1.0), sky);
	vec3 tint = COLOR.rgb;
	float polish = 0.06 + 0.24 * kind + 0.19 * metal + 0.24 * lens;
	if (quality > 0) {
		// Follow the long grain around curved forms, independent of the camera.
		vec2 grain = vec2(local.z * 3.1, local.y * 5.0 + local.x * 2.7);
		vec2 cloth = vec2(local.x - local.z, local.y + local.x + local.z) * 5.0;
		vec2 uv = mix(mix(UV, grain, wood), cloth, fabric);
		vec3 sample_rgb = texture(surfaces, uv).rgb;
		float wear = sample_rgb.r;
		float texture_value = mix(mix(wear, sample_rgb.g, wood), sample_rgb.b, fabric);
		tint *= 1.0 + (texture_value - 0.5) * (0.73 + 0.38 * wood + 0.42 * fabric);
		polish *= 0.63 + 0.75 * wear;
		if (quality >= 2) {
			float grit = texture(surfaces, uv * 2.4).r;
			float chip = smoothstep(0.75, 0.97, wear + 0.25 * UV2.x + 0.2 * (grit - 0.5));
			tint += (grit - 0.5) * 0.07 + chip * (0.035 + 0.24 * metal);
		}
	}
	tint *= 1.0 - wood * (0.11 + 0.17 * key);
	vec3 base = tint * (fill + vec3(0.59, 0.51, 0.40) * key);
	float horizon = smoothstep(-0.07, 0.18, r.y);
	float glow = pow(max(0.0, dot(r, vec3(-0.51, 0.79, 0.34))), 14.0);
	float rim = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	vec3 sunlight = vec3(1.0, 0.87, 0.72) * glow;
	vec3 sky_light = vec3(0.74, 0.85, 0.98) * (0.33 * horizon + 0.35 * rim);
	base += polish * (sky_light + 0.62 * sunlight + UV2.x * 0.085);
	base = mix(base, COLOR.rgb * 1.3, step(0.99, kind));
	ALBEDO = OUTPUT_IS_SRGB ? base : pow(max(base, vec3(0.0)), vec3(2.2));
}
