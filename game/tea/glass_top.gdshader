// The top of the tea in a glass: you look down through it, foam floats on it, and the lantern lies in it.
// liquid/surface.gd puts the net there and tells it the rings.
shader_type spatial;
render_mode cull_back, specular_disabled, shadows_disabled;
#include "res://tea/glass.gdshaderinc"
#include "res://liquid/wet.gdshaderinc"
uniform vec4 rings[6];
uniform mat4 to_glass;              // from the world into the glass's own space
uniform vec3 lamp : source_color = vec3(1.0, 0.72, 0.42);
varying vec2 q;
varying vec3 at;

float high(vec2 s) {
	float h = 0.0;
	for (int i = 0; i < 6; i++) {
		if (rings[i].w > 0.0) {
			float d = length(s - rings[i].xy) - rings[i].z * 1.5;
			h += rings[i].w * exp(-rings[i].z * 2.6) * sin(d * 15.0) * exp(-d * d * 14.0);
		}
	}
	return h + churn * 0.05 * (sin(s.x * 7.0 + TIME * 17.0) * sin(s.y * 6.0 - TIME * 14.0));
}

void vertex() {
	q = VERTEX.xz;
	float h = high(q);
	VERTEX.y = h * 0.5;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	float h = high(q);
	vec2 g = vec2(high(q + vec2(0.05, 0.0)) - h, high(q + vec2(0.0, 0.05)) - h) / 0.05;
	float edge = smoothstep(0.80, 1.0, length(q));           // it climbs up the glass a little
	vec3 n = normalize(vec3(-g.x - q.x * edge * 0.5, 1.0, -g.y - q.y * edge * 0.5));
	vec3 p = (to_glass * vec4(at, 1.0)).xyz;
	if (length(p.xz) > wall_at(p.y)) {                       // the net is cut off exactly at the glass
		discard;
	}
	p.y = min(p.y, 0.0970);
	vec3 d = normalize((to_glass * vec4(refract(-v, n, 0.75), 0.0)).xyz);
	vec3 col = through(p - up * 0.0006, d, vec3(0.92, 0.78, 0.58) * 0.85);
	float r = length(q);
	// foam: a ring at the glass first, then rafts of bubbles in the middle
	float a = atan(q.y, q.x) + swirl * 0.7;
	vec2 s = vec2(cos(a), sin(a)) * r;
	float cells = textureLod(grit, s * 0.42 + seed, 0.0).b;
	float fine = textureLod(grit, s * 1.35 + seed * 2.0, 0.0).g;
	vec4 m = mirror(n, v, 1.0);
	if (open_dot(FRAGCOORD.xy, plain * step(m.x + m.z * 0.5, 0.25) * step(r, 0.94))) {
		discard;
	}
	float covers = smoothstep(1.04 - foam * 0.62, 1.10 - foam * 0.40, r * 0.80 + cells * 0.45);
	covers = max(covers, smoothstep(0.90, 0.97, r) * smoothstep(0.02, 0.10, foam));
	vec3 froth = vec3(0.86, 0.60, 0.31) * (0.42 + 0.95 * fine);
	col = mix(col, froth, covers * smoothstep(0.01, 0.06, foam) * 0.92);
	m *= 1.0 - 0.8 * covers;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = clamp(col, 0.0, 1.0);
	EMISSION = lamp * (m.x * 0.55 + m.z * 0.16) + col * 0.06;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.62 + 0.30 * clamp(dot(NORMAL, LIGHT), 0.0, 1.0)) / PI;
}
