// The white of an egg once it has set, from both sides. What is still like glass is left out here, see egg_film.gdshader
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
#include "res://pan/egg.gdshaderinc"
#include "res://cooking/browning.gdshaderinc"
uniform float under_brown = 0.0;
uniform float top_brown = 0.0;
uniform float hot = 0.0;                 // it fries: blisters come and go under it
uniform float wet = 0.0;
uniform float gone = 0.0;                // how much of it has been eaten, from one side
uniform vec3 warmth = vec3(0.40, 0.235, 0.12);
varying vec2 p;
varying float q;
varying float set_;
varying float edge_brown;
varying float is_top;

void vertex() {
	q = UV.x;
	is_top = UV2.x;
	vec4 r = egg_ray(UV.y);
	float dq = q > 0.9 ? -0.08 : 0.08;
	vec3 v;
	vec3 a;
	vec3 b;
	if (UV2.x > 0.5) {
		v = egg_top(q, UV.y);
		a = egg_top(max(q + dq, 0.02), UV.y);
		b = egg_top(max(q, 0.02), UV.y + 0.03125);
	} else {
		v = egg_under(q, UV.y);
		a = egg_under(max(q + dq, 0.02), UV.y);
		b = egg_under(max(q, 0.02), UV.y + 0.03125);
	}
	vec3 v2 = UV2.x > 0.5 ? egg_top(max(q, 0.02), UV.y) : egg_under(max(q, 0.02), UV.y);
	vec3 n = normalize(cross(b - v2, (a - v2) * sign(dq)));
	NORMAL = UV2.x > 0.5 ? n : -n;
	VERTEX = v;
	p = v.xz;
	set_ = r.y;
	edge_brown = r.w;
}

void fragment() {
	vec4 r = vec4(1.0, set_, 0.0, edge_brown);
	float done = egg_set(q, r, p) + beaten * 0.35;
	if (done < 0.5) {
		discard;
	}
	if (gone > 0.0 && p.x + 0.006 * sin(p.y * 260.0) + 0.004 * sin(p.y * 610.0) > mix(0.075, -0.075, gone)) {
		discard;
	}
	float grain = egg_noise(floor(p * 520.0) * 0.61);
	float coarse = egg_noise(p * 170.0 + 9.0);
	// lace: where it is thin and brown it has little holes
	float lace = smoothstep(0.80, 1.0, q + (coarse - 0.5) * 0.30) * edge_brown;
	if (lace > 0.42 && grain > 0.90 && q < 0.985) {
		discard;
	}
	vec3 white = mix(vec3(0.70, 0.66, 0.56), vec3(0.83, 0.79, 0.69), smoothstep(0.5, 1.0, done));
	white *= 0.93 + 0.10 * egg_noise(p * 60.0);
	vec3 gold = mix(vec3(0.76, 0.54, 0.20), vec3(0.86, 0.68, 0.36), coarse * 0.7 + 0.3 * egg_noise(p * 48.0)) * (0.90 + 0.14 * egg_noise(p * 300.0));
	vec3 c = mix(white, gold, egg_mixed(p));
	float b;
	if (is_top > 0.5) {
		b = max(edge_brown * smoothstep(0.66, 1.0, q + (coarse - 0.5) * 0.34) * 1.15, top_brown * (0.45 + 0.75 * coarse));
	} else {
		b = max(under_brown * (0.45 + 0.80 * coarse) * (0.75 + 0.35 * q), edge_brown * smoothstep(0.70, 1.0, q + (coarse - 0.5) * 0.3) * 1.1);
	}
	c = browned(c, b, grain);
	// an omelette sets in folds and has small holes where steam came through
	float fold = egg_noise(p * vec2(120.0, 74.0) + egg_noise(p * 55.0) * 4.0);
	c *= 1.0 - beaten * is_top * (0.20 * smoothstep(0.55, 0.30, fold) + 0.24 * step(0.88, egg_noise(p * 240.0 + 17.0)));
	// blisters
	float t = floor(TIME * 9.0);
	vec2 cell = floor(p * 210.0);
	float pop = step(0.93, fract(sin(dot(cell, vec2(41.3, 17.7)) + t * 3.1) * 9173.3)) * hot * smoothstep(0.55, 0.9, q) * is_top;
	c += vec3(0.16, 0.13, 0.08) * pop;
	ALBEDO = c;
	SPECULAR = 0.35 + 0.3 * wet;
	ROUGHNESS = mix(0.42, 0.30, wet);
	IRRADIANCE = vec4(warmth, 1.0);
}
