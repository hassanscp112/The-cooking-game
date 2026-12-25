// The tea in a glass, seen from the side. It is drawn solid, because a full glass is a lens: whatever is behind it is only light and dark.
shader_type spatial;
render_mode cull_back, specular_disabled, shadows_disabled;
#include "res://tea/glass.gdshaderinc"
varying vec3 p;
varying vec3 n_;
varying vec3 eye;

void vertex() {
	p = VERTEX;
	n_ = NORMAL;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	float under = full_to(p);
	if (under < 0.0 || open_dot(FRAGCOORD.xy, plain)) {
		discard;
	}
	vec3 v = normalize(eye - p);
	vec3 n = normalize(n_);
	float face = clamp(dot(n, v), 0.0, 1.0);
	vec3 d = refract(-v, n, 0.75);
	// what lies behind: the far wall gathers the light of the fire and the lantern into one bright band, the sides stay dark
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), v));
	float x = dot(p.xz, side.xz) / wall_at(p.y);                // -1 left edge, 1 right edge, as you see it
	float band = exp(-pow((x - 0.30) / 0.30, 2.0)) + 0.55 * exp(-pow((x + 0.42) / 0.16, 2.0));
	float edge = smoothstep(0.70, 0.98, abs(x));
	vec3 behind = vec3(1.00, 0.86, 0.66) * (0.34 + 0.80 * band) * (1.0 - 0.72 * edge) + vec3(0.9, 0.7, 0.45) * 0.5 * smoothstep(0.90, 0.96, abs(x)) * (1.0 - smoothstep(0.97, 1.0, abs(x)));
	behind *= mix(1.25, 0.85, smoothstep(0.016, 0.075, p.y));    // more of it comes in from the pale saucer below
	vec3 col = through(p, d, behind);
	// foam: small golden bubbles that hang at the top
	float thick = 0.0007 + foam * 0.0042;
	float cells = textureLod(grit, vec2(atan(p.z, p.x) * 0.9 + seed, p.y * 40.0), 0.0).b;
	float froth = step(under, thick * (0.80 + 0.4 * cells)) * step(0.02, foam);
	col = mix(col, vec3(0.80, 0.56, 0.30) * (0.55 + 0.75 * cells), froth * 0.85);
	// air the stream has torn down with it
	float a = atan(p.z, p.x);
	float bub = 0.0;
	for (int i = 0; i < 2; i++) {                            // a few big ones, many fine ones
		float fine = i == 0 ? 1.0 : 1.9;
		vec2 b = vec2(a * 5.09 * fine + swirl * fine, p.y * 250.0 * fine - TIME * (6.0 + float(i) * 2.0));
		vec2 cell = floor(b);
		vec2 h = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3))) + seed + float(i)) * 43758.5);
		float size = 0.10 + 0.24 * fract(h.x * 7.0 + h.y);
		float there = step(1.0 - churn * (0.22 + 0.33 * float(i)) * smoothstep(0.080, 0.0, under), h.x);
		bub += there * (1.0 - smoothstep(size * 0.6, size, length(fract(b) - 0.35 - h * 0.3))) * (0.45 + 0.75 * h.y);
	}
	col += vec3(0.70, 0.44, 0.22) * min(bub, 1.0) * 0.6;
	ALBEDO = clamp(col, 0.0, 1.0);
	EMISSION = col * 0.06;
}

void light() {
	// light goes in on one side and comes out on the other: nearly the same from everywhere, and more from behind
	float back = pow(clamp(dot(-LIGHT, VIEW), 0.0, 1.0), 3.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.62 + 0.25 * clamp(dot(NORMAL, LIGHT), 0.0, 1.0) + 1.1 * back) / PI;
}
