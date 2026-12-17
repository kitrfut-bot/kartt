shader_type spatial;
render_mode unshaded, fog_disabled;

uniform vec4 accent = vec4(0.38, 0.92, 1.0, 1.0);
uniform int level = 1;
uniform bool foreground = false;
uniform float recharge = 0.0;
uniform vec3 crest;
varying vec3 local;
varying float broadside;

void vertex() {
	local = VERTEX * 100.0;
	broadside = abs(NORMAL.x);
	// Fold tall feathers below the foreground sight line, leaving the emblem intact.
	if (foreground && COLOR.a > 0.95 && UV2.x > 0.5) {
		VERTEX.y -= 0.86 * max(VERTEX.y - 0.04, 0.0);
	}
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (foreground && PROJECTION_MATRIX[3][3] == 0.0) {
		POSITION.z = mix(POSITION.z, POSITION.w, 0.80);
	}
}

float hash(vec2 p) {
	vec3 h = fract(vec3(p.xyx) * vec3(0.1031, 0.11369, 0.13787));
	h += dot(h, h.yzx + 19.19);
	return fract((h.x + h.y) * h.z);
}

// Fold a six-pointed crystal into a single half-arm.
float flake(vec2 p) {
	p = abs(p);
	if (p.x > p.y * 0.57735) {
		p = abs(vec2(0.5 * p.x - 0.86603 * p.y, 0.86603 * p.x + 0.5 * p.y));
	}
	float stem = max(p.x - 0.043, p.y - 0.83);
	float fork = max(abs(p.y - p.x - 0.38) - 0.056, p.x - 0.23);
	float thorn = abs(p.y - 0.73) + p.x - 0.11;
	float core = abs(p.y - 0.23) - 0.04;
	float d = min(min(stem, fork), min(core, thorn));
	float aa = max(fwidth(d), 0.005);
	return 1.0 - smoothstep(-aa * 0.5, aa * 0.5, d);
}

void fragment() {
	vec2 side = vec2(-local.z, local.y);
	vec2 p = side + abs(local.x) * vec2(0.48, 0.66);
	float evo = float(level - 1) / 6.0;
	float phase = p.x - p.y * 0.85;
	float sweep = abs(fract(phase / 141.0 - TIME * 0.27) - 0.5);
	float shine = 0.25 * exp(-30.0 * sweep) + 0.30 * exp(-138.0 * sweep);
	float curtain = sin(phase * 0.15 - TIME * 1.8 + sin(p.y * 0.38 + TIME));
	vec3 ink = vec3(0.022, 0.055, 0.135);
	vec3 ivory = vec3(0.96, 0.995, 1.0);
	float bias = min(min(accent.r, accent.g), accent.b) * 0.94;
	vec3 dye = (accent.rgb - bias) / max(1.0 - bias, 0.16);
	vec3 polar = mix(vec3(0.19, 0.72, 1.0), vec3(0.34, 0.17, 0.99), dye.g * dye.b);
	vec3 glow = mix(dye, polar, (0.22 + 0.20 * curtain) * (0.5 + 0.5 * evo));
	vec3 navy = vec3(0.033, 0.067, 0.17) + glow * 0.12;

	// Triangular ice facets stay anchored to the model as the camera orbits.
	vec2 lattice = vec2(p.x + p.y * 0.6, p.y * 1.15) * 0.16;
	vec2 cell = fract(lattice);
	float facet = hash(floor(lattice) + step(cell.x, cell.y) * 0.5);
	float edge = min(abs(cell.x - cell.y), min(cell.y, 1.0 - cell.y));
	float vein = 1.0 - smoothstep(0.0, 0.024 + fwidth(edge), edge);
	vec3 n = normalize(NORMAL);
	vec3 refl = reflect(-VIEW, n);
	float rim = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	float sky = smoothstep(-0.25, 0.40, refl.y);
	float sun = pow(max(0.0, dot(refl, vec3(-0.50, 0.79, 0.35))), 13.0);
	float light = 0.66 + 0.39 * max(0.0, dot(n, vec3(-0.42, 0.76, 0.49)));
	float family = COLOR.a;
	vec3 paint;
	float emissive = 0.0;
	if (family > 0.95) {
		float cut = COLOR.r;
		paint = mix(ink, glow, smoothstep(0.07, 0.80, cut));
		paint = mix(paint, ivory, smoothstep(0.68, 0.98, cut));
		paint *= 0.60 + 0.39 * facet + 0.26 * smoothstep(0.0, 9.0, side.y);
		emissive = COLOR.g;
		if (COLOR.b > 0.5) {
			vec2 delta = (side - crest.xy) / crest.z;
			float glyph = flake(delta * 1.29);
			float pulse = 0.68 + 0.24 * sin(TIME * 2.5);
			vec2 d = abs(delta);
			float hex = max(d.x, dot(d, vec2(0.50, 0.866)));
			float border = 1.0 - smoothstep(0.010, 0.036, abs(hex - 0.71));
			paint = mix(ink, glow, pulse * (1.0 - smoothstep(0.0, 0.75, hex)) + 0.8 * border);
			paint = mix(paint, ivory, glyph);
			emissive = glyph + 0.45 * border + 0.08;
		}
	} else {
		// Snow caps and ribbons across the original material groups.
		float slope = abs(fract((p.x + 3.0) / 24.0) - 0.5) * 13.0;
		float snow = p.y - slope - 0.75;
		float band = abs(fract((phase + 7.0) / 29.0) - 0.5);
		float enamel = smoothstep(0.22, 0.24, band) - smoothstep(0.32, 0.33, band);
		float trim = 1.0 - smoothstep(0.012, 0.021, abs(band - 0.17));
		float cap = smoothstep(-0.16, 0.16, snow);
		float ice = smoothstep(0.0, 0.38, abs(snow + 0.47));
		float blue = step(0.665, family) - step(0.68, family);
		float steel = step(0.6, family) - step(0.665, family);
		paint = mix(navy, glow, (0.10 + 0.14 * evo) * facet + 0.14 * steel);
		paint *= 0.77 + 0.46 * facet;
		vec3 snow_tint = mix(accent.rgb, ivory, 0.60 + 0.38 * facet);
		paint = mix(paint, snow_tint, cap * (0.82 + 0.16 * steel - 0.54 * blue));
		paint = mix(paint, ink, 1.0 - smoothstep(0.051, 0.079, abs(band - 0.275)));
		paint = mix(paint, glow, enamel);
		paint = mix(paint, ivory, max(trim, 1.0 - ice));
		paint += (0.10 + 0.12 * evo) * vein * facet * accent.rgb;
		vec2 stamp = vec2(mod(phase + 7.0, 29.0) - 14.5, side.y + 2.4);
		float rune = flake(vec2(stamp.x + stamp.y * 0.85, stamp.y) * 0.42);
		rune *= smoothstep(0.46, 0.86, broadside);
		paint = mix(paint, accent.rgb, rune * 0.82);
		emissive = max(enamel * 0.48, max(rune, 1.0 - ice));
		if (family > 0.06 && family < 0.22) {
			paint = mix(ink * 0.6, navy, COLOR.r * 1.1);
			emissive = 0.0;
		} else if (family < 0.06 || COLOR.r > 0.72) {
			paint = mix(glow, ivory, facet * 0.85);
			emissive = 0.45;
		} else if (family > 0.83) {
			paint = mix(ink, glow, sky * 0.68);
			emissive = 0.15;
		}
	}
	vec3 result = paint * light;
	result += (0.10 * sky + 0.20 * rim + 0.095 * UV2.x) * mix(glow, ivory, 0.5);
	result += 0.39 * sun + emissive * accent.rgb * (0.15 + 0.21 * evo);
	result += shine * (0.35 + 0.45 * evo + emissive) * mix(accent.rgb, ivory, 0.42);

	// Tiny stars wink through the ice between light sweeps.
	vec2 field = p * 0.27;
	float star = hash(floor(field));
	vec2 offset = abs(fract(field) - 0.27 - vec2(star, fract(star * 7.5)) * 0.46);
	float ray = max(offset.x, offset.y) + 5.0 * min(offset.x, offset.y);
	float twinkle = smoothstep(0.84, 1.0, sin(TIME * 3.0 + star * 52.0));
	result += (1.0 - smoothstep(0.0, 0.42, ray)) * twinkle * (foreground ? 0.42 : 0.32 + evo);
	if (recharge > 0.0) {
		float wave = abs(-local.z + local.y * 0.6 - mix(-12.0, 117.0, recharge));
		float band = 1.0 - smoothstep(1.2, 14.0, wave);
		result += sin(recharge * 3.14159) * (accent.rgb * (0.28 + band) + ivory * pow(band, 5.0));
	}
	if (foreground) {
		result *= 0.83;
	}
	ALBEDO = OUTPUT_IS_SRGB ? result : pow(max(result, vec3(0.0)), vec3(2.2));
}
