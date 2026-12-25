// The glass itself: only its edges, its thick foot, a thin line of gold and what is mirrored in it. Drawn after the ink.
shader_type spatial;
render_mode cull_back, specular_disabled, unshaded, depth_draw_never, shadows_disabled;
uniform float level = 0.016;
uniform vec3 up = vec3(0.0, 1.0, 0.0);
uniform vec3 foot = vec3(0.30, 0.24, 0.17);                 // what shines through the thick glass under the tea
uniform float plain = 0.0;                                  // 1: there is only water in it
uniform vec3 lamp : source_color = vec3(1.0, 0.74, 0.46);
varying vec3 p;
varying vec3 n_;
varying vec3 eye;

void vertex() {
	p = VERTEX;
	n_ = NORMAL;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 v = normalize(eye - p);
	vec3 n = normalize(n_);
	float face = clamp(dot(n, v), 0.0, 1.0);
	float air = smoothstep(-0.001, 0.001, dot(p, up) / max(up.y, 0.2) - level);      // no tea behind it here
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), v));
	float x = dot(normalize(n.xz + vec2(1e-5)), side.xz);
	float low = 1.0 - smoothstep(0.0150, 0.0175, p.y);
	// edges: dark first, then a thin bright line inside of it
	float dark = 1.0 - smoothstep(0.16, 0.34, face);
	float line = smoothstep(0.28, 0.36, face) * (1.0 - smoothstep(0.42, 0.58, face));
	vec3 col = mix(vec3(0.55, 0.52, 0.46), vec3(0.055, 0.050, 0.046), dark);
	float a = mix(0.03 + 0.30 * line, 0.72, dark) * mix(0.35, 1.0, max(air, low));
	col = mix(col, foot * (0.55 + 0.9 * line + 0.5 * smoothstep(0.2, 0.8, x)), low * (1.0 - dark));
	a = mix(a, 0.86, low * (1.0 - dark * 0.3));
	// gold: one line under the rim, one fine one below it
	float gold = (1.0 - smoothstep(0.0012, 0.0017, abs(p.y - 0.0945))) + 0.8 * (1.0 - smoothstep(0.0004, 0.0009, abs(p.y - 0.0885)));
	col = mix(col, vec3(0.66, 0.42, 0.13) * (0.45 + 0.9 * smoothstep(-0.2, 0.9, x) + 0.5 * line), clamp(gold, 0.0, 1.0));
	a = max(a, clamp(gold, 0.0, 1.0) * 0.92);
	// the rim catches the light
	float rim = smoothstep(0.0964, 0.0974, p.y);
	col = mix(col, vec3(0.95, 0.86, 0.72), rim * 0.8);
	a = max(a, rim * 0.8);
	// the lantern: one long mark on the left, a small one on the right, bent by the waist
	float mark = (1.0 - smoothstep(0.05, 0.09, abs(x + 0.62))) * smoothstep(0.022, 0.030, p.y) * (1.0 - smoothstep(0.076, 0.090, p.y));
	mark += 0.7 * (1.0 - smoothstep(0.03, 0.06, abs(x - 0.74))) * smoothstep(0.018, 0.024, p.y) * (1.0 - smoothstep(0.034, 0.044, p.y));
	col = mix(col, lamp, clamp(mark, 0.0, 1.0));
	a = max(a, clamp(mark, 0.0, 1.0) * 0.62);
	// water: the top of it is a bright line, and what is behind it a little darker
	float line_ = 1.0 - smoothstep(0.0004, 0.0011, abs(dot(p, up) / max(up.y, 0.2) - level));
	col = mix(col, vec3(0.80, 0.76, 0.66), line_ * plain);
	a = max(a, line_ * plain * 0.55);
	a = mix(a, max(a, 0.14), plain * (1.0 - air) * (1.0 - low));
	if (dot(n.xz, p.xz) < 0.0) {                             // the far wall, seen through the near one
		col = mix(vec3(0.60, 0.56, 0.48), vec3(0.50, 0.32, 0.11), clamp(gold, 0.0, 1.0));
		col = mix(col, vec3(0.75, 0.66, 0.54), rim * 0.8);
		a = max(0.05 + 0.25 * dark, max(clamp(gold, 0.0, 1.0) * 0.75, rim * 0.6));
	}
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
