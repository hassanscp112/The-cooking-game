// A sheep or a duck, bent by numbers. Shapes: tools/art/village/beasts.py. UV2.x: part * 100 + light * 100, y: how much of the movement a corner shares * 100. UV in metres.
// Sheep, INSTANCE_CUSTOM: x how its legs stand (-1 to 1), y how far down its head is, z which way it looks, w how far it lies. COLOR: its wool; a: 1 it wears the bell.
// Duck: x how far it stands on its head, y how its head turns in its sleep, z how its feet paddle. COLOR: its feathers.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

#include "res://look/evening.gdshaderinc"
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform bool swims = false;
varying vec3 at;
varying flat vec4 coat;
varying flat float part;
varying float light;
varying vec3 rest;                                          // where a corner is while the sheep stands: the wool's curls hang on that
varying vec3 rest_n;

vec3 turn_x(vec3 v, vec3 m, float a) {                       // forward and down
	v -= m;
	return m + vec3(v.x, v.y * cos(a) - v.z * sin(a), v.y * sin(a) + v.z * cos(a));
}

vec3 turn_y(vec3 v, vec3 m, float a) {
	v -= m;
	return m + vec3(v.x * cos(a) + v.z * sin(a), v.y, v.z * cos(a) - v.x * sin(a));
}

void vertex() {
	rest = VERTEX;
	rest_n = NORMAL;
	vec4 how = INSTANCE_CUSTOM;
	part = floor(UV2.x / 100.0 + 0.001);
	light = fract(UV2.x / 100.0 + 0.001) / 0.99;
	float share = UV2.y / 100.0;
	coat = COLOR;
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	const vec3 O = vec3(0.0);
	if (swims) {
		if (part == 1.0) {
			v = turn_y(v, vec3(0.0, 0.1, 0.05), how.y * share * 0.35);
			n = turn_y(n, O, how.y * share * 0.35);
			v.y -= 0.05 * how.x * share;
		} else if (part == 3.0) {
			v = turn_x(v, vec3(0.0, -0.03, -0.08), -how.x * (0.9 + 0.5 * how.z * (share * 2.0 - 1.0)));
		}
		v = turn_x(v, vec3(0.0, 0.02, -0.03), how.x * 1.75);
		n = turn_x(n, O, how.x * 1.75);
		v.y -= 0.03 * how.x;
	} else {
		float legs = part == 2.0 || part == 5.0 ? 1.0 : part == 3.0 || part == 4.0 ? -1.0 : 0.0;
		if (legs != 0.0) {
			float back = part > 3.5 ? 1.0 : 0.0;
			vec3 hip = vec3(v.x, 0.42, mix(0.27, -0.34, back));
			float swing = how.x * legs;
			v.y += abs(swing) * 0.03 * step(v.y, 0.25);
			v = turn_x(v, hip, -swing * 0.50);
			n = turn_x(n, O, -swing * 0.50);
			v = mix(v, vec3(v.x * 1.25, 0.03 + v.y * 0.24, v.z + mix(0.10, 0.12, back) * (1.0 - v.y / 0.42)), how.w);
		} else {
			if (part == 1.0 || part == 7.0 || part == 8.0) {
				if (part == 7.0 && coat.a < 0.5) {
					v = vec3(0.0, 0.5, 0.2);
				}
				v = turn_y(v, vec3(0.0, 0.62, 0.36), how.z * share);
				v = turn_x(v, vec3(0.0, 0.60, 0.33), how.y * 1.18 * share);
				n = turn_x(turn_y(n, O, how.z * share), O, how.y * 1.18 * share);
				v.y -= 0.12 * how.y * share;
			}
			v.y -= 0.045 * how.y * smoothstep(-0.2, 0.45, VERTEX.z) + 0.30 * how.w;
			v.y += 0.018 * abs(how.x) * (1.0 - how.w);
			v.y = max(v.y, mix(-1.0, 0.012, how.w));
		}
	}
	VERTEX = v;
	NORMAL = n;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	NORMAL = normalize(NORMAL);
	vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
	vec2 spot = floor(UV * 150.0);
	vec3 col;
	if (swims) {
		vec2 q = (spot + 0.5) / 150.0 * vec2(30.0, 34.0);
		q.y += 0.5 * sin(UV.x * 31.0);
		float row = floor(q.y);
		float rim = smoothstep(0.45, 1.0, fract(q.y) + pow(fract(q.x + 0.5 * mod(row, 2.0)) - 0.5, 2.0) * 1.8);
		col = coat.rgb * (1.0 - 0.34 * rim) * (0.86 + 0.24 * hash(vec2(floor(q.x + 0.5 * mod(row, 2.0)), row)));
		if (part == 1.0) {
			col = mix(coat.rgb * 0.75, vec3(0.05, 0.085, 0.06), coat.a) * (0.85 + 0.3 * hash(spot));
		} else if (part == 3.0) {
			col = vec3(0.42, 0.22, 0.07);
		} else if (part == 2.0) {
			col *= 0.80;
		}
	} else {
		vec3 side = abs(rest_n);                            // curls from the side they are seen from, so that none is stretched
		vec2 q = side.y > max(side.x, side.z) ? rest.xz : side.x > side.z ? rest.zy : rest.xy;
		float grain = dot(texture(tiles, vec3(q * 1.15, 20.0)).rgb, vec3(0.3, 0.59, 0.11)) / 0.46;
		col = coat.rgb * mix(1.0, grain, 0.75) * (0.94 + 0.12 * hash(floor(q * 60.0)));
		if (part >= 1.0 && part < 6.0) {
			col = vec3(0.062, 0.054, 0.048) * (0.8 + 0.45 * hash(spot));
		} else if (part == 7.0) {
			col = (UV.x > 8.0 ? vec3(0.13, 0.075, 0.04) : vec3(0.42, 0.25, 0.11)) * (0.8 + 0.4 * hash(floor(rest.xy * 150.0)));      // the strap, the bell
		}
	}
	vec3 left = past_people(at);
	EMISSION = col * (light * left.x * from_sky(face) + mix(0.35, 1.0, light) * left.y * from_sun(at, face));
	ALBEDO = col * light;
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
