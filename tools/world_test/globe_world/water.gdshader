shader_type spatial;
render_mode fog_disabled, unshaded, shadows_disabled;
#include "world.gdshaderinc"
// The open sea on the same squares as the ground. Waves lower than a few pieces of the square lie down flat with the distance, as softly as the ground does.
uniform float clock = 0.0;
uniform float reach = 5.0;
varying vec2 p_;
varying vec3 flat_at;
varying vec2 tilt;
varying vec4 b_;
const vec4 WAVES[5] = { vec4(0.9, 0.43, 64.0, 0.55), vec4(0.62, 0.78, 37.0, 0.33), vec4(0.98, -0.2, 21.0, 0.19), vec4(0.3, 0.95, 12.5, 0.10), vec4(0.8, -0.6, 7.3, 0.055) };

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	float step_ = size / 16.0;
	vec2 g = floor(VERTEX.xz * 16.0 + 0.5);
	vec2 p = MODEL_MATRIX[3].xz + g * step_;
	float k = smooth_ * smoothstep(0.80, 0.98, away(p) / (size * reach));
	g -= mod(g, 2.0) * k;
	p = MODEL_MATRIX[3].xz + g * step_;
	float wide = step_ * (1.0 + k);
	vec2 rise;
	b_ = base(p, rise);
	float calm = smoothstep(2.0, -7.0, b_.r);
	float y = 0.0;
	tilt = vec2(0.0);
	vec2 in_c = zero_in_c * WIDE.z + p;                        // the waves repeat every 300 m x whole numbers, so the edge of the map has no seam either
	for (int i = 0; i < 5; i++) {
		vec2 w = round(normalize(WAVES[i].xy) * WIDE.z / WAVES[i].z) / WIDE.z * TAU;
		float amp = WAVES[i].w * calm * (1.0 - smoothstep(0.10, 0.28, wide / WAVES[i].z));
		float a = dot(w, in_c) - clock * sqrt(9.8 * length(w));
		y += amp * sin(a);
		tilt += amp * cos(a) * w;
	}
	p_ = p;
	flat_at = vec3(p.x, y, p.y);
	VERTEX = vec3(g.x / 16.0, y, g.y / 16.0);
	VERTEX.y -= drop(p - MAIN_CAM_INV_VIEW_MATRIX[3].xz);
}

void fragment() {
	float d = distance(flat_at, eye);
	float dot_ = max(d / 290.0, 0.02);
	vec2 rise;
	vec4 b = base(p_, rise);
	float deep = flat_at.y - (b.r + pattern(p_, b, lods(dot_)));
	if (deep < -0.4) {
		discard;
	}
	vec3 l = vec3(max(log2(dot_ * vec2(9.0, 4.0) * 1024.0 / 300.0), vec2(0.0)), 0.0);
	vec2 r1 = textureLod(steep_c, fract(zero_in_c * 9.0) + p_ / WIDE.z * 9.0 + vec2(clock * 0.021, clock * 0.013), l.x).ba;
	vec2 r2 = textureLod(steep_c, fract(zero_in_c * 4.0) + p_ / WIDE.z * 4.0 - vec2(clock * 0.008, -clock * 0.011), l.y).ba;
	vec3 n = normalize(vec3(-tilt.x - (r1.x + r2.x) * 1.8, 1.0, -tilt.y - (r1.y + r2.y) * 1.8));
	vec3 way = normalize(flat_at - CAMERA_POSITION_WORLD);
	// seen from low down one only sees the sides of the waves that lean towards one
	n = normalize(mix(n, vec3(0.0, 1.0, 0.0), 0.5 * smoothstep(300.0, 4000.0, d)));
	float look = max(dot(-way, n), 0.02);
	float mirror = 0.03 + 0.80 * pow(1.0 - look, 4.0);
	vec3 up = reflect(way, n);
	up.y = abs(up.y);
	vec3 shallow = vec3(0.16, 0.42, 0.40), open_ = vec3(0.035, 0.13, 0.20);
	vec3 body = mix(shallow, open_, 1.0 - exp(-max(deep, 0.0) * 0.16));
	body = mix(vec3(0.60, 0.55, 0.42), body, 1.0 - exp(-max(deep, 0.0) * 1.1));
	vec3 col = mix(body * (0.75 + 0.5 * max(dot(n, normalize(sun_way)), 0.0)), sky_colour(up), mirror * 0.8);
	col += by_sun * pow(max(dot(up, normalize(sun_way)), 0.0), 220.0) * 1.1;
	float foam = smoothstep(0.75, 0.15, deep + 0.35 * sin(clock * 0.8 + p_.x * 0.05 + p_.y * 0.04) + 0.4 * (r1.x - r2.y) * 8.0);
	col = mix(col, vec3(0.90, 0.92, 0.90), foam * (1.0 - smoothstep(300.0, 2500.0, d)) * 0.8);
	ALBEDO = as_written(clamp(col, 0.0, 1.0));
	FOG = vec4(as_written(sky_colour(vec3(way.x, 0.0, way.z))), hazy(CAMERA_POSITION_WORLD, flat_at));
}
