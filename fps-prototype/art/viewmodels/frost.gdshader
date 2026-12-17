shader_type spatial;
render_mode unshaded, fog_disabled;

uniform vec4 accent = vec4(0.38, 0.92, 1.0, 1.0);
uniform int level = 1;
uniform bool foreground = false;
uniform vec3 crest;
varying vec3 local;

void vertex() {
	local = VERTEX * 100.0;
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
	float shine = 0.30 * exp(-26.0 * sweep) + 0.37 * exp(-138.0 * sweep);
	float curtain = sin(phase * 0.15 - TIME * 1.8 + sin(p.y * 0.38 + TIME));
	vec3 ink = vec3(0.022, 0.055, 0.135);
	vec3 ivory = vec3(0.96, 0.995, 1.0);
	vec3 dye = clamp((accent.rgb - 0.36) * 1.54, 0.0, 1.0);
	vec3 polar = mix(vec3(0.16, 0.78, 1.0), vec3(0.39, 0.26, 1.0), dye.g * dye.b);
	vec3 glow = mix(dye, polar, (0.28 + 0.24 * curtain) * (0.5 + 0.5 * evo));
	vec3 navy = mix(vec3(0.06, 0.13, 0.29), glow * 0.48, 0.42);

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
	float light = 0.77 + 0.34 * max(0.0, dot(n, vec3(-0.42, 0.76, 0.49)));
	float family = COLOR.a;
	vec3 paint;
	float emissive = 0.0;
	if (family > 0.95) {
		float cut = COLOR.r;
		paint = mix(ink, glow, smoothstep(0.02, 0.70, cut));
		paint = mix(paint, ivory, smoothstep(0.63, 0.98, cut));
		paint *= 0.90 + 0.22 * facet;
		emissive = COLOR.g;
		if (COLOR.b > 0.5) {
			vec2 delta = (side - crest.xy) / crest.z;
			float glyph = flake(delta * 1.18);
			float pulse = 0.52 + 0.15 * sin(TIME * 2.5);
			paint = mix(ink, glow, pulse * (1.0 - smoothstep(0.0, 0.8, length(delta))));
			paint = mix(paint, ivory, glyph);
			emissive = glyph + 0.12;
		}
	} else {
		// Snow caps and ribbons across the original material groups.
		float slope = abs(fract((p.x + 3.0) / 24.0) - 0.5) * 13.0;
		float snow = p.y - slope + 0.7;
		float band = abs(fract((phase + 7.0) / 29.0) - 0.5);
		float enamel = smoothstep(0.22, 0.24, band) - smoothstep(0.32, 0.33, band);
		float trim = 1.0 - smoothstep(0.012, 0.021, abs(band - 0.17));
		float cap = smoothstep(-0.16, 0.16, snow);
		float ice = smoothstep(0.0, 0.38, abs(snow + 0.47));
		float steel = step(0.6, family) - step(0.665, family);
		paint = mix(navy, glow, (0.15 + 0.24 * evo) * facet + 0.14 * steel);
		paint = mix(paint, mix(accent.rgb, ivory, 0.62 + 0.35 * facet), cap * (0.78 + 0.22 * steel));
		paint = mix(paint, glow, enamel);
		paint = mix(paint, ivory, max(trim, 1.0 - ice));
		paint += (0.12 + 0.16 * evo) * vein * facet * accent.rgb;
		emissive = max(enamel * 0.50, 1.0 - ice);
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
	result += (0.18 * sky + 0.32 * rim + 0.14 * UV2.x) * mix(glow, ivory, 0.5);
	result += 0.53 * sun + emissive * accent.rgb * (0.18 + 0.28 * evo);
	result += shine * (0.35 + 0.5 * evo + emissive) * mix(accent.rgb, ivory, 0.42);

	// Tiny stars wink through the ice between light sweeps.
	vec2 field = p * 0.27;
	float star = hash(floor(field));
	vec2 offset = abs(fract(field) - 0.5);
	float ray = max(offset.x, offset.y) + 5.0 * min(offset.x, offset.y);
	float twinkle = smoothstep(0.77, 1.0, sin(TIME * 3.0 + star * 52.0));
	result += (1.0 - smoothstep(0.0, 0.58, ray)) * twinkle * (0.32 + evo);
	ALBEDO = OUTPUT_IS_SRGB ? result : pow(max(result, vec3(0.0)), vec3(2.2));
}
