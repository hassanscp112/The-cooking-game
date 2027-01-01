// Small things that only follow the time, nobody has to count them: swifts high over the roofs, butterflies over the beds, glow-worms in the grass at night.
// COLOR: its colour. INSTANCE_CUSTOM: four numbers of its own from 0 to 1. The transform is only its home.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://look/evening.gdshaderinc"
uniform int kind = 0;                        // 0 swift, 1 butterfly, 2 glow-worm
uniform float day = 1.0;                     // 0: night
varying vec3 at;
varying float bright;

vec3 high_way(float s, vec4 own) {            // wide loops that never close the same way
	float a = s * (0.34 + 0.12 * own.x) + own.y * 6.283;
	float r = 17.0 + 14.0 * own.z + 6.0 * sin(s * 0.23 + own.w * 6.283);
	return vec3(cos(a) * r * 1.35, 15.0 + 7.0 * own.w + 3.5 * sin(s * 0.41 + own.x * 6.283), sin(a) * r + 7.0 * sin(a * 2.0 + own.z * 6.283));
}

vec3 low_way(float s, vec4 own) {             // from flower to flower round its home
	return vec3(1.5 * sin(s * 0.31 + own.x * 6.283) + 0.5 * sin(s * 1.27 + own.y * 6.283), 0.55 + 0.32 * sin(s * 0.73 + own.z * 6.283) + 0.10 * sin(s * 5.3 + own.w * 6.283), 1.5 * sin(s * 0.37 + own.w * 6.283) + 0.5 * sin(s * 1.13 + own.z * 6.283));
}

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	vec3 home = MODEL_MATRIX[3].xyz;
	vec3 v = VERTEX;
	bright = 1.0;
	if (kind == 2) {
		float beat = smoothstep(0.1, 0.8, sin(TIME * (0.5 + 0.35 * own.x) + own.y * 6.283) * 0.5 + 0.5);
		bright = beat * (1.0 - day);
		vec3 right = INV_VIEW_MATRIX[0].xyz, up = INV_VIEW_MATRIX[1].xyz;
		float far = length(home - CAMERA_POSITION_WORLD);
		at = home + (right * v.x + up * v.y) * (0.020 + 0.0026 * far) * step(0.03, bright);
	} else {
		vec3 p = kind == 0 ? high_way(TIME, own) : low_way(TIME, own);
		vec3 q = kind == 0 ? high_way(TIME + 0.12, own) : low_way(TIME + 0.12, own);
		vec3 z = normalize(q - p);
		vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), z));
		if (kind == 0) {                       // it leans into the curve, beats its wings for a while and then sails
			vec3 r = high_way(TIME + 0.5, own) - p;
			float lean = clamp(dot(normalize(r), x) * 1.6, -0.8, 0.8);
			vec3 y = cross(z, x);
			x = x * cos(lean) - y * sin(lean);
			v.y += abs(v.x) * 0.55 * sin(TIME * 34.0 + own.x * 9.0) * smoothstep(0.0, 0.3, sin(TIME * 0.7 + own.y * 6.283));
		} else {
			z = normalize(vec3(z.x, z.y * 0.4, z.z));
			x = normalize(cross(vec3(0.0, 1.0, 0.0), z));
			float a = 0.15 + 1.25 * abs(sin(TIME * (8.5 + 3.0 * own.x) + own.y * 6.283));
			v = vec3(v.x * cos(a), abs(v.x) * sin(a), v.z);
		}
		vec3 y = cross(z, x);
		at = home + p + (x * v.x + y * v.y + z * v.z) * step(0.12, day);
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

void fragment() {
	if (kind == 2) {
		if (length(UV - 0.5) > 0.5) {
			discard;
		}
		ALBEDO = COLOR.rgb * bright;
	} else {
		ALBEDO = COLOR.rgb * (kind == 1 && length(UV) > 0.8 ? 0.35 : 1.0) * (from_sky(vec3(0.0, 1.0, 0.0)) + 0.55 * from_sun(at, vec3(0.0, 1.0, 0.0)));
	}
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
