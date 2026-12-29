// Everything people have made in the marsh: bundles, mats, ropes, planks, tarred boats. One paint for all, so that a house is one call to draw.
// Corner colour: how open it lies (r), which tile (g, whole number; 240: a flame shines through), tint and how light (b, 16 steps each), how high over the ground (a, 12 m).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/stuff.gdshaderinc"
#include "res://lands/marsh/lamps.gdshaderinc"
uniform float level = -1e6;
uniform sampler2D mere : filter_linear, repeat_disable;       // where water is, for the light it throws up
uniform vec4 hall = vec4(0.0, 0.0, 1.0, 0.0);                 // the great hall: its middle (x, z), which way it lies (x, z)
uniform vec4 hall_is = vec4(12.0, 3.3, 5.2, 0.0);             // how far to its woven ends, half its width, its height, its floor
uniform float flame = 0.0;
varying vec3 at;
varying vec3 way;
varying float up;
varying float open;
varying flat float tile;
varying flat vec3 mine;

const vec3 TINTS[10] = vec3[10](vec3(1.02, 0.97, 0.94), vec3(1.10, 1.05, 1.02), vec3(0.72, 0.69, 0.70), vec3(0.70, 0.27, 0.20), vec3(0.24, 0.33, 0.40),
		vec3(0.98, 0.70, 0.40), vec3(0.62, 0.66, 0.48), vec3(0.22, 0.19, 0.19), vec3(1.30, 1.28, 1.24), vec3(0.95, 1.00, 1.10));

void vertex() {
	vec3 p = VERTEX;
	if (INSTANCE_CUSTOM.z > 0.002) {                          // it floats
		vec3 foot = MODEL_MATRIX[3].xyz;
		float t = TIME * 0.7 + foot.x;
		p.y += 0.018 * sin(t) + p.x * 0.006 * sin(t * 0.73 + 1.0) + p.z * 0.035 * sin(t * 0.91);
		VERTEX = p;
	}
	at = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	up = COLOR.a * 12.0;
	open = COLOR.r;
	tile = floor(COLOR.g * 255.0 + 0.5);
	int b = int(COLOR.b * 255.0 + 0.5);
	mine = TINTS[min(b / 16, 9)] * (0.62 + 0.76 * float(b % 16) / 15.0) * (0.92 + 0.16 * INSTANCE_CUSTOM.y);
}

float arched(float w, float y) {                              // 1 on the roof of the hall, less inside
	return pow(abs(w) / hall_is.y, 2.25) + pow(max(y, 0.0) / hall_is.z, 2.25);
}

/// how much light one of its woven ends lets through at this spot: the same bundles as in tools/art/lands/marsh_houses.py
float woven_end(float w, float y, float soft) {
	if (abs(w) < 0.98 && y < 2.7) {
		return 1.0;                                            // the door
	}
	float i = floor(w / 0.42);
	float d = 9.0;
	for (int k = -1; k <= 2; k++) {
		float n = i + float(k);
		d = min(d, abs(w - (n * 0.42 + 0.142 * cos(3.14159 * (y / 0.95 + n)))));
	}
	float free = mix(step(0.068, d), 0.45, soft);
	return free * step(1.05, y) * step(arched(w, y), 0.94);
}

void fragment() {
	if (CAMERA_POSITION_WORLD.y < level && at.y < level) {
		discard;
	}
	vec3 eye = CAMERA_POSITION_WORLD;
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 face = normalize(way);
	if (tile > 200.0) {                                        // woven of thin strips, a flame behind it
		vec3 c = stuff(12.0, UV * 2.0, far, 0.8);
		float gap = smoothstep(0.30, 0.10, dot(c, GREY));
		vec3 day = c * mine * (from_sky(face) + from_sun(face, sun_free(at, up + 0.4)));
		float beat = 0.90 + 0.10 * sin(TIME * 7.0 + at.x * 3.0) * sin(TIME * 4.3 + at.z);
		ALBEDO = through_air(mix(day, vec3(1.15, 0.66, 0.27) * (0.62 + 0.75 * gap) * beat, flame), at, eye);
	} else {
		float along = max(dot(-look, face), 0.05);
		vec3 col = stuff(tile, UV * 2.0, far, along) * mine;
		float free = sun_free(at + vec3(face.x, 0.0, face.z) * 0.7, up + 0.45);
		vec3 light = from_sky(face) * open * 1.45 + from_sun(face, free * mix(0.35, 1.0, open)) + from_fire(at, face) + from_lamps(at, face);
		vec2 ax = hall.zw;
		vec2 rel = at.xz - hall.xy;
		float u = dot(rel, ax);
		float w = dot(rel, vec2(-ax.y, ax.x));
		float y = at.y - hall_is.w;
		if (abs(u) < hall_is.x && arched(w, y) < 1.12) {         // inside the hall: a low sun comes through its woven ends
			float su = dot(sun_to.xz, ax);
			if (abs(su) > 0.05 && sun_to.y > 0.0) {
				float t = (sign(su) * hall_is.x - u) / su;
				vec2 there = vec2(w + dot(sun_to.xz, vec2(-ax.y, ax.x)) * t, y + sun_to.y * t);
				light += sun_light * (clamp(dot(face, sun_to), 0.0, 1.0) * 1.5 + 0.12) * woven_end(there.x, there.y, smoothstep(9.0, 34.0, t)) * step(there.y, hall_is.z);
			}
		}
		// the water throws the sun back up: slow bright nets under bridges, on boats and walls
		vec3 back = vec3(sun_to.x, -sun_to.y, sun_to.z);
		float catches = max(dot(face, back) + 0.12, 0.0);
		if (catches > 0.0 && at.y < 6.0 && sun_to.y > 0.03 && far < 90.0) {
			vec2 p = at.xz - back.xz / back.y * at.y;
			vec2 here = p / NEAR_WIDE + 0.5;
			float wet = smoothstep(0.0, 0.03, textureLod(mere, here, 0.0).r);
			if (wet > 0.0) {
				float a = textureLod(drifting, p * vec2(0.115, 0.090) + TIME * vec2(0.012, 0.007), 0.0).r;
				float b = textureLod(drifting, p.yx * vec2(0.083, 0.121) - TIME * vec2(0.009, 0.013), 0.0).r;
				float net = pow(clamp(1.0 - abs(a - b) * 11.0, 0.0, 1.0), 2.0);
				light += sun_light * catches * wet * (0.10 + 0.95 * net) * sun_free(vec3(p.x, 0.0, p.y), 0.2) * smoothstep(6.0, 2.5, at.y) * 0.75;
			}
		}
		ALBEDO = through_air(col * light, at, eye);
	}
}
